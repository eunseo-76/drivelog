"""개발용: 지난 며칠의 운행 기록을 서비스 함수로 만든다. DEBUG일 때만 동작한다."""

import random
import uuid
from datetime import datetime, time, timedelta

from django.conf import settings
from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand, CommandError
from django.db import transaction
from django.utils import timezone

from logbook import services
from logbook.models import ArriveSource, CargoEventKind, DepartSource, Shift
from masters.models import Customer, ItemType, Place, Process, Vehicle

SEED = 42
START_KM = 150_000


class Command(BaseCommand):
    help = "개발용: 지난 며칠의 근무·회차·정차·인수·인계를 만든다. clear_logbook 뒤에 쓴다."

    def add_arguments(self, parser):
        parser.add_argument("--days", type=int, default=5, help="며칠 치를 만들지 (기본 5)")
        parser.add_argument(
            "--open",
            dest="open_shifts",
            action="store_true",
            help="차마다 지금 진행 중인 근무도 하나씩 만든다",
        )

    @transaction.atomic
    def handle(self, *args, days, open_shifts, **options):
        if not settings.DEBUG:
            raise CommandError("DEBUG가 꺼진 서버에서는 실행할 수 없습니다.")
        if Shift.objects.exists():
            raise CommandError("운행 기록이 이미 있습니다. clear_logbook을 먼저 실행하세요.")

        seeder = _Seeder(random.Random(SEED))
        drivers = list(
            get_user_model()
            .objects.filter(is_active=True, groups__name="driver")
            .order_by("username")[:2]
        )
        vehicles = list(Vehicle.objects.filter(active=True).order_by("name")[:2])
        if len(drivers) < 2 or len(vehicles) < 2:
            raise CommandError("기사(driver 그룹) 2명과 사용 중인 차량 2대가 필요합니다.")

        today = timezone.localdate()
        count = 0
        for offset in range(days, 0, -1):
            day = today - timedelta(days=offset)
            plans = [
                (drivers[0], vehicles[0], _at(day, 19, seeder.rng.randint(30, 59)), 11),
                (drivers[1], vehicles[1], _at(day, 8, seeder.rng.randint(0, 20)), 9),
            ]
            for driver, vehicle, started_at, hours in plans:
                if started_at + timedelta(hours=hours) < timezone.now():
                    seeder.make_shift(
                        driver, vehicle, started_at, started_at + timedelta(hours=hours)
                    )
                    count += 1
        if open_shifts:
            for driver, vehicle in zip(drivers, vehicles, strict=True):
                seeder.make_open_shift(driver, vehicle, timezone.now())
                count += 1
        self.stdout.write(self.style.SUCCESS(f"근무 {count}개를 만들었습니다."))


def _at(day, hour, minute):
    """그 날 hour:minute (서버 시간대)."""
    return timezone.make_aware(datetime.combine(day, time(hour, minute)))


class _Seeder:
    """근무 하나를 실제 앱 순서대로 기록한다: 기지 출발 → 거래처 → 기지 도착 반복."""

    def __init__(self, rng):
        self.rng = rng
        self.base = Place.objects.get(is_base=True, active=True)
        self.places = list(Place.objects.filter(is_base=False, active=True))
        self.customers = list(Customer.objects.filter(active=True))
        self.products = list(ItemType.objects.filter(active=True, is_product=True))
        self.others = list(ItemType.objects.filter(active=True, is_product=False))
        self.processes = list(Process.objects.filter(active=True))
        self.km = {}
        self.partly_dropped = set()

    def make_shift(self, driver, vehicle, started_at, end_by):
        """started_at에 시작해서 end_by 전까지 회차를 돌고 종료한다."""
        start_km = self.km.get(vehicle.pk, START_KM)
        shift, _ = services.start_shift(
            user=driver, id=uuid.uuid4(), vehicle=vehicle, started_at=started_at, start_km=start_km
        )
        now = started_at + timedelta(minutes=self.rng.randint(3, 8))
        stop = self._arrive(driver, shift, self.base, now)
        while now < end_by - timedelta(hours=1):
            now += timedelta(minutes=self.rng.randint(5, 20))
            if self.rng.random() < 0.2:
                now += timedelta(minutes=self.rng.randint(70, 150))
            now, stop = self._run(driver, shift, stop, now)
        end_km = start_km + self.rng.randint(30, 90)
        services.end_shift(shift=shift, ended_at=now + timedelta(minutes=5), end_km=end_km)
        self.km[vehicle.pk] = end_km

    def make_open_shift(self, driver, vehicle, now):
        """지금 진행 중인 근무. 몇 회차를 돈 뒤 거래처에서 물건을 싣고 머물거나 막 출발한 상태."""
        last_end = (
            Shift.objects.filter(vehicle=vehicle, ended_at__isnull=False)
            .order_by("-ended_at")
            .values_list("ended_at", flat=True)
            .first()
        )
        started_at = now - timedelta(minutes=300)
        if last_end is not None:
            started_at = max(started_at, last_end + timedelta(minutes=10))
        start_km = self.km.get(vehicle.pk, START_KM)
        shift, _ = services.start_shift(
            user=driver, id=uuid.uuid4(), vehicle=vehicle, started_at=started_at, start_km=start_km
        )
        t = started_at + timedelta(minutes=3)
        stop = self._arrive(driver, shift, self.base, t)
        # 회차 하나가 최대 150분쯤이라, 끝이 지금보다 앞서도록 여유를 둔다.
        while t < now - timedelta(minutes=200):
            t, stop = self._run(driver, shift, stop, t + timedelta(minutes=5))
        t = max(t + timedelta(minutes=2), now - timedelta(minutes=30))
        services.depart(user=driver, stop=stop, departed_at=t, depart_source=DepartSource.BUTTON)
        place = self.rng.choice(self.places)
        stop = self._arrive(driver, shift, place, t + timedelta(minutes=10))
        for minute in (12, 13):
            self._pick_up(driver, stop, place, t + timedelta(minutes=minute))
        if self.rng.random() < 0.5:
            services.depart(
                user=driver,
                stop=stop,
                departed_at=t + timedelta(minutes=20),
                depart_source=DepartSource.BUTTON,
            )

    def _run(self, driver, shift, base_stop, now):
        """기지에서 출발해 거래처 1~3곳을 돌고 기지로 돌아온다. (도착 시각, 기지 정차)"""
        services.depart(
            user=driver, stop=base_stop, departed_at=now, depart_source=DepartSource.BUTTON
        )
        empty = self.rng.random() < 0.15
        loaded = []
        for place in self.rng.sample(self.places, self.rng.randint(1, 3)):
            now += timedelta(minutes=self.rng.randint(8, 25))
            stop = self._arrive(driver, shift, place, now)
            if not empty:
                now = self._drop_some(driver, stop, loaded, now)
                for _ in range(self.rng.randint(0, 2)):
                    now += timedelta(minutes=self.rng.randint(1, 3))
                    loaded.append(self._pick_up(driver, stop, place, now))
            now += timedelta(minutes=self.rng.randint(4, 12))
            services.depart(
                user=driver, stop=stop, departed_at=now, depart_source=DepartSource.BUTTON
            )
        now += timedelta(minutes=self.rng.randint(8, 25))
        base_stop = self._arrive(driver, shift, self.base, now)
        for cargo in loaded:
            now += timedelta(minutes=1)
            self._drop(driver, base_stop, cargo, now)
        return now, base_stop

    def _arrive(self, driver, shift, place, now):
        stop, _ = services.arrive(
            user=driver,
            id=uuid.uuid4(),
            shift=shift,
            place=place,
            arrive_source=ArriveSource.MANUAL,
            arrived_at=now,
        )
        return stop

    def _pick_up(self, driver, stop, place, now):
        """물건 하나를 인수한다. 제품이면 LOT, 아니면 수량."""
        fields = {"customer": self.rng.choice(self.customers), "requester": place}
        if self.products and self.rng.random() < 0.6:
            fields["item_type"] = self.rng.choice(self.products)
            fields["lot_count"] = self.rng.randint(2, 12)
            if self.processes:
                fields["process"] = self.rng.choice(self.processes)
        else:
            fields["item_type"] = self.rng.choice(self.others)
            fields["qty"] = self.rng.randint(1, 5)
        cargo, _ = services.pick_up(
            user=driver,
            id=uuid.uuid4(),
            event_id=uuid.uuid4(),
            stop=stop,
            recorded_at=now,
            **fields,
        )
        return cargo

    def _drop_some(self, driver, stop, loaded, now):
        """실린 물건 중 일부를 여기서 내린다. 제품은 가끔 일부 인계."""
        for cargo in list(loaded):
            roll = self.rng.random()
            if roll < 0.4:
                now += timedelta(minutes=1)
                self._drop(driver, stop, cargo, now)
                loaded.remove(cargo)
            elif (
                roll < 0.55 and (cargo.lot_count or 0) >= 2 and cargo.pk not in self.partly_dropped
            ):
                now += timedelta(minutes=1)
                self.partly_dropped.add(cargo.pk)
                services.drop_off(
                    user=driver,
                    id=uuid.uuid4(),
                    cargo=cargo,
                    stop=stop,
                    kind=CargoEventKind.PARTIAL_DROPOFF,
                    recorded_at=now,
                    lot_count=self.rng.randint(1, cargo.lot_count - 1),
                )
        return now

    def _drop(self, driver, stop, cargo, now):
        services.drop_off(
            user=driver,
            id=uuid.uuid4(),
            cargo=cargo,
            stop=stop,
            kind=CargoEventKind.DROPOFF,
            recorded_at=now,
        )
