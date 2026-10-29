import uuid

from django.db import models


class BaseModel(models.Model):
    """모든 모델의 공통 부모. id(UUID), 만든 시각, 고친 시각."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    created_at = models.DateTimeField("만든 시각", auto_now_add=True)
    updated_at = models.DateTimeField("고친 시각", auto_now=True)

    class Meta:
        abstract = True
