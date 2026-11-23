"""분석 화면(설계서 14~17)의 집계. 데이터를 바꾸지 않는다."""

from collections import Counter
from dataclasses import dataclass
from datetime import date

from django.db.models import Count, Exists, OuterRef, Sum

from logbook.models import CargoEvent, Run, Shift, Stop
from logbook.queries import find_picked_up_cargos, find_product_lots
from masters.models import Customer, Vehicle

TOP_ITEMS = 3


@dataclass(frozen=True)
class AnalysisFilter:
    """분석 조건: 근무 날짜 범위(야간은 시작한 날), 차량(없으면 전체)."""

    start: date
    end: date
    vehicle: Vehicle | None = None


def find_period_shifts(f):
    """조건에 맞는 근무."""
    shifts = Shift.objects.filter(work_date__range=(f.start, f.end))
    if f.vehicle is not None:
        shifts = shifts.filter(vehicle=f.vehicle)
    return shifts


@dataclass(frozen=True)
class AnalysisSummary:
    """위쪽 숫자 칸: 회차, 근무한 날, 인수·인계, 제품 LOT."""

    run_count: int
    work_days: int
    cargo_event_count: int
    product_lots: int


@dataclass(frozen=True)
class CustomerRow:
    """고객사 한 곳의 숫자. 다른 고객사와 더하거나 비율로 쓰지 않는다."""

    customer: Customer
    cargo_event_count: int
    product_lots: int
    top_items: list[tuple[str, int]]
    cargo_count: int
    visit_count: int


@dataclass(frozen=True)
class CustomerAnalysis:
    """고객사 탭(설계서 14)."""

    summary: AnalysisSummary
    customers: list[CustomerRow]


def find_summary(shifts):
    """근무들의 회차 수, 근무한 날 수, 인수·인계 수, 제품 LOT."""
    return AnalysisSummary(
        run_count=Run.objects.filter(shift__in=shifts).count(),
        work_days=shifts.values("work_date").distinct().count(),
        cargo_event_count=CargoEvent.objects.filter(stop__shift__in=shifts).count(),
        product_lots=find_product_lots(shifts),
    )


def find_customer_analysis(f):
    """고객사별 인수·인계, 제품 LOT, 많이 실은 품목·공정, 맡긴 물건, 거래처 방문. 인수·인계 많은 순."""
    shifts = find_period_shifts(f)
    events = dict(
        CargoEvent.objects.filter(stop__shift__in=shifts)
        .values_list("cargo__customer")
        .annotate(n=Count("pk"))
    )
    cargos = find_picked_up_cargos(shifts)
    lots = dict(
        cargos.filter(item_type__is_product=True)
        .values_list("customer")
        .annotate(n=Sum("lot_count"))
    )
    items = _items_by_customer(cargos)
    rows = [
        CustomerRow(
            customer=customer,
            cargo_event_count=events.get(customer.pk, 0),
            product_lots=lots.get(customer.pk) or 0,
            top_items=items.get(customer.pk, Counter()).most_common(TOP_ITEMS),
            cargo_count=sum(items.get(customer.pk, Counter()).values()),
            visit_count=_visit_count(shifts, customer),
        )
        for customer in Customer.objects.filter(pk__in=events.keys())
    ]
    rows.sort(key=lambda row: row.cargo_event_count, reverse=True)
    return CustomerAnalysis(summary=find_summary(shifts), customers=rows)


def _items_by_customer(cargos):
    """고객사별 물건 수를 품목·공정 이름으로 센다. 공정이 있으면 공정, 없으면 품목."""
    counts = {}
    rows = cargos.values_list("customer", "item_type__name", "process__name")
    for customer_id, item_name, process_name in rows:
        counts.setdefault(customer_id, Counter())[process_name or item_name] += 1
    return counts


def _visit_count(shifts, customer):
    """이 고객사 물건을 싣거나 내리러 기지 아닌 거래처에 들른 정차 수."""
    handled_here = CargoEvent.objects.filter(stop=OuterRef("pk"), cargo__customer=customer)
    return (
        Stop.objects.filter(shift__in=shifts, place__is_base=False)
        .filter(Exists(handled_here))
        .count()
    )
