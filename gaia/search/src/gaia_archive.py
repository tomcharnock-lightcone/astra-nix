"""Download from the Gaia archive (ESA) and CDS, patiently.

The archive drops connections under load, as it did in the week Gaia DR4 opened, so
every download retries with a growing wait, and writes its file only once it has a
whole, non-empty body.
"""

from __future__ import annotations

import os
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

TAP = "https://gea.esac.esa.int/tap-server/tap"
DATALINK = "https://gea.esac.esa.int/data-server/data"
HIPS2FITS = "https://alasky.cds.unistra.fr/hips-image-services/hips2fits"


class FetchFailed(RuntimeError):
    """A download failed after every try, or was refused."""


def _request(url: str, data: dict[str, str] | None) -> urllib.request.Request:
    body = urllib.parse.urlencode(data).encode() if data is not None else None
    return urllib.request.Request(url, data=body, headers={"User-Agent": "gaia-black-hole"})


def fetch(
    url: str,
    dest: Path,
    *,
    data: dict[str, str] | None = None,
    tries: int = 8,
    wait: float = 10.0,
    opener=urllib.request.urlopen,
) -> Path:
    """Download ``url`` (a POST of ``data`` if given) to ``dest``, retrying on failure.

    Connection errors, server errors (HTTP 5xx) and empty bodies are retried, waiting
    ``wait``, then twice that, and so on. A client error (HTTP 4xx) is not: the request
    itself is wrong. ``dest`` is written only when a whole body has arrived.
    """
    dest = Path(dest)
    last = "no attempt"
    for attempt in range(tries):
        if attempt:
            time.sleep(wait * 2 ** (attempt - 1))
        try:
            with opener(_request(url, data), timeout=300) as response:
                body = response.read()
        except urllib.error.HTTPError as error:
            if error.code < 500:
                raise FetchFailed(f"{url}: HTTP {error.code}, not retried") from error
            last = f"HTTP {error.code}"
            continue
        except (urllib.error.URLError, ConnectionError, TimeoutError, OSError) as error:
            last = repr(error)
            continue
        if not body:
            last = "empty body"
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=dest.parent, delete=False) as part:
            part.write(body)
        umask = os.umask(0)
        os.umask(umask)
        os.chmod(part.name, 0o666 & ~umask)  # a temporary file is private; this one isn't
        os.replace(part.name, dest)
        return dest
    raise FetchFailed(f"{url}: gave up after {tries} tries; last: {last}")


def tap_query(adql: str, dest: Path, *, poll: float = 5.0, timeout: float = 1800.0) -> Path:
    """Run an ADQL query as an asynchronous TAP job and save its result as CSV.

    The synchronous service stops at a few thousand rows; a job has no such limit.
    """
    params = {"REQUEST": "doQuery", "LANG": "ADQL", "FORMAT": "csv", "QUERY": adql, "PHASE": "RUN"}
    with tempfile.TemporaryDirectory() as tmp:
        # The archive answers a new job with a redirect to the job's own URL.
        job = None
        for attempt in range(8):
            if attempt:
                time.sleep(10.0 * 2 ** (attempt - 1))
            try:
                with urllib.request.urlopen(_request(f"{TAP}/async", params), timeout=300) as r:
                    job = r.geturl()
                break
            except (urllib.error.URLError, ConnectionError, TimeoutError, OSError):
                continue
        if job is None or not job.startswith(f"{TAP}/async/"):
            raise FetchFailed(f"could not start a TAP job for: {adql[:80]}...")
        started = time.monotonic()
        while True:
            phase = fetch(f"{job}/phase", Path(tmp) / "phase").read_text().strip()
            if phase == "COMPLETED":
                break
            if phase in ("ERROR", "ABORTED"):
                error = fetch(f"{job}/error", Path(tmp) / "error", tries=2).read_text()
                raise FetchFailed(f"TAP job {phase}: {error[:500]}")
            if time.monotonic() - started > timeout:
                raise FetchFailed(f"TAP job still {phase} after {timeout:.0f} s: {job}")
            time.sleep(poll)
    return fetch(f"{job}/results/result", dest)
