"""Tests for the archive helpers. No network: a fake opener plays scripted responses."""

import io
import urllib.error

import pytest

from gaia_archive import FetchFailed, fetch


class FakeResponse(io.BytesIO):
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()


def scripted(*outcomes):
    calls = []

    def opener(request, timeout=None):
        calls.append(request)
        outcome = outcomes[min(len(calls), len(outcomes)) - 1]
        if isinstance(outcome, BaseException):
            raise outcome
        return FakeResponse(outcome)

    return opener, calls


def http_error(code):
    return urllib.error.HTTPError("https://example.org", code, "error", {}, None)


def test_fetch_retries_then_succeeds(tmp_path):
    opener, calls = scripted(ConnectionResetError(), ConnectionResetError(), b"a,b\n1,2\n")
    dest = fetch("https://example.org/x", tmp_path / "x.csv", wait=0, opener=opener)
    assert dest.read_bytes() == b"a,b\n1,2\n"
    assert len(calls) == 3


def test_fetch_rejects_empty_body(tmp_path):
    opener, _ = scripted(b"")
    with pytest.raises(FetchFailed):
        fetch("https://example.org/x", tmp_path / "x.csv", tries=3, wait=0, opener=opener)
    assert not (tmp_path / "x.csv").exists()


def test_fetch_gives_up_after_tries(tmp_path):
    opener, calls = scripted(http_error(500))
    with pytest.raises(FetchFailed):
        fetch("https://example.org/x", tmp_path / "x.csv", tries=2, wait=0, opener=opener)
    assert len(calls) == 2


def test_fetch_does_not_retry_a_client_error(tmp_path):
    opener, calls = scripted(http_error(400))
    with pytest.raises(FetchFailed):
        fetch("https://example.org/x", tmp_path / "x.csv", tries=5, wait=0, opener=opener)
    assert len(calls) == 1
