from enum import StrEnum

"""검증 오류 코드. 앱은 메시지가 아니라 이 코드로 분기한다."""


class ErrorCode(StrEnum):
    DEFAULT_CUSTOMER_NOT_LINKED = "default_customer_not_linked"
    INVALID_TIME_FORMAT = "invalid_time_format"
    INVALID_VERSION_FORMAT = "invalid_version_format"
    SHIFT_OVERLAP = "shift_overlap"
    OUTSIDE_SHIFT_TIME = "outside_shift_time"
    SHIFT_MISMATCH = "shift_mismatch"
    LOT_COUNT_REQUIRED = "lot_count_required"
    PRODUCT_ONLY_FIELD = "product_only_field"
    INACTIVE_PLACE = "inactive_place"
    PARTIAL_EXCEEDS_LOT = "partial_exceeds_lot"
    DROPOFF_BEFORE_PICKUP = "dropoff_before_pickup"
    OUTSIDE_STOP_TIME = "outside_stop_time"
    CONFLICT = "conflict"
    OPEN_SHIFT_EXISTS = "open_shift_exists"
    SHIFT_ALREADY_ENDED = "shift_already_ended"
    OPEN_STOP_EXISTS = "open_stop_exists"
    STOP_ALREADY_DEPARTED = "stop_already_departed"
    DEPART_IN_FUTURE = "depart_in_future"
    CARGO_ON_OTHER_VEHICLE = "cargo_on_other_vehicle"
    CARGO_ALREADY_DROPPED = "cargo_already_dropped"
    ID_CONFLICT = "id_conflict"
