from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator

from api.deps import CLIENT_ID_PATTERN, TICKER_PATTERN


class StoplossRequest(BaseModel):
    ticker: str = Field(pattern=TICKER_PATTERN)
    entry_price: Optional[float] = Field(default=None, gt=0, lt=10_000_000)

    @field_validator("ticker")
    @classmethod
    def upper_ticker(cls, value):
        return value.upper()


class HeadlineCheckRequest(BaseModel):
    text: str = Field(min_length=1, max_length=300)
    ticker: Optional[str] = Field(default=None, pattern=TICKER_PATTERN)
    client_id: Optional[str] = Field(default=None, pattern=CLIENT_ID_PATTERN)

    @field_validator("text")
    @classmethod
    def strip_text(cls, value):
        value = value.strip()
        if not value:
            raise ValueError("text tidak boleh kosong")
        return value

    @field_validator("ticker")
    @classmethod
    def upper_ticker(cls, value):
        if value is None:
            return value
        return value.upper()


class FeedbackRequest(BaseModel):
    headline_id: int = Field(gt=0, lt=2**63)
    user_label: Literal["negative", "neutral", "positive"]
    client_id: Optional[str] = Field(default=None, pattern=CLIENT_ID_PATTERN)
