from datetime import date
from decimal import Decimal
from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator, model_validator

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


class PortfolioItem(BaseModel):
    ticker: str = Field(pattern=TICKER_PATTERN)
    usd: float = Field(gt=0, le=1_000_000_000, allow_inf_nan=False)

    @field_validator("ticker")
    @classmethod
    def upper_ticker(cls, value):
        return value.upper()


class SimulationRequest(BaseModel):
    client_id: str = Field(pattern=CLIENT_ID_PATTERN)
    type: Literal["forward", "backtest"]
    portfolio: list[PortfolioItem] = Field(min_length=1, max_length=10)
    horizon_days: int = Field(ge=1, le=63)
    scenarios: int = Field(default=5000, ge=100, le=10_000)
    start_date: Optional[date] = None

    @model_validator(mode="after")
    def check_portfolio_and_start(self):
        tickers = {item.ticker for item in self.portfolio}
        if len(tickers) != len(self.portfolio):
            raise ValueError("ticker tidak boleh berulang")
        if self.type == "backtest":
            if self.start_date is None:
                raise ValueError("start_date wajib untuk backtest")
            if not date(2018, 1, 1) <= self.start_date <= date.today():
                raise ValueError("start_date di luar rentang")
        return self


class PaperOrderRequest(BaseModel):
    ticker: str = Field(pattern=TICKER_PATTERN)
    side: Literal["buy", "sell"]
    type: Literal["market", "limit", "stop"]
    qty: int = Field(ge=1, le=1_000_000)
    # four decimals is what the database stores; more would be rounded silently, so they are rejected
    limit_price: Optional[Decimal] = Field(default=None, gt=0, lt=10_000_000, decimal_places=4, allow_inf_nan=False)
    stop_price: Optional[Decimal] = Field(default=None, gt=0, lt=10_000_000, decimal_places=4, allow_inf_nan=False)

    @field_validator("ticker")
    @classmethod
    def upper_ticker(cls, value):
        return value.upper()

    @model_validator(mode="after")
    def check_prices(self):
        wanted = {"market": (None, None), "limit": ("limit_price", None), "stop": (None, "stop_price")}[self.type]
        if (self.limit_price is not None) != (wanted[0] is not None):
            raise ValueError("limit_price hanya untuk order limit")
        if (self.stop_price is not None) != (wanted[1] is not None):
            raise ValueError("stop_price hanya untuk order stop")
        return self
