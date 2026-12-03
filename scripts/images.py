"""
Intermezzo — photo of the day (shared by generate_facts.py and image_facts.py)
==============================================================================
Finds a freely licensed photo for a fact: the lead image of the Wikipedia page
the fact cites, looked up on Wikimedia Commons with its licence and author.

Only images whose licence allows reuse *with modification* are kept (the app
crops photos to fit and blurs them until the answer), so: public domain, CC0,
CC BY, CC BY-SA.
Rejected: non-free files, NC (non-commercial) and ND (no derivatives) licences.

Stored on the fact as:
  "image": {"url": <800px thumbnail>, "credit": "<author>", "license": "CC BY-SA 3.0",
            "licenseUrl": "https://…", "page": "https://commons.wikimedia.org/wiki/File:…"}
Python 3.9+, standard library only.
"""

import html
import json
import re
import urllib.parse
import urllib.request
from typing import Optional, Tuple

USER_AGENT = "Intermezzo/1.0 (+https://github.com/Radiit/intermezzo; fact-of-the-day app)"
TIMEOUT = 15
THUMB_WIDTH = 800
MIN_WIDTH = 400
OK_MIME = {"image/jpeg", "image/png", "image/webp", "image/svg+xml", "image/tiff"}


def _get_json(url: str) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
        return json.loads(resp.read().decode("utf-8"))


def wiki_title_from_url(url: str) -> Optional[Tuple[str, str]]:
    """('en', 'Octopus') for https://en.wikipedia.org/wiki/Octopus, else None."""
    parsed = urllib.parse.urlparse(url or "")
    m = re.fullmatch(r"([a-z\-]+)\.(?:m\.)?wikipedia\.org", parsed.netloc or "")
    if not m or not parsed.path.startswith("/wiki/"):
        return None
    title = urllib.parse.unquote(parsed.path[len("/wiki/"):]).split("#")[0]
    if not title or ":" in title:  # Special:, File:, Talk: pages have no lead photo
        return None
    return m.group(1), title.replace("_", " ")


def license_ok(meta: dict) -> Tuple[bool, str, str]:
    """(allowed, short name, licence URL) from Commons extmetadata."""
    def value(key: str) -> str:
        return str((meta.get(key) or {}).get("value", "")).strip()

    if value("NonFree").lower() == "true":
        return False, value("LicenseShortName"), ""
    code = value("License").lower()
    short = value("LicenseShortName")
    if any(tag in code for tag in ("-nc", "-nd")) or re.search(r"\bN[CD]\b", short):
        return False, short, ""
    allowed = (code.startswith(("cc-by", "cc0", "pd"))
               or short.lower().startswith(("public domain", "cc0", "cc by"))
               or code in {"public domain"})
    return allowed, short or code, value("LicenseUrl")


def clean_credit(raw: str) -> str:
    """Plain-text author from Commons' HTML Artist field, at most 80 characters."""
    text = html.unescape(re.sub(r"<[^>]+>", " ", raw or ""))
    text = re.sub(r"\s+", " ", text).strip()
    return (text[:77] + "…") if len(text) > 80 else text


def _strip_query(url: str) -> str:
    return url.split("?", 1)[0]


def page_image_name(lang: str, title: str) -> Optional[str]:
    q = urllib.parse.urlencode({"action": "query", "titles": title, "prop": "pageimages", "piprop": "name",
                                "format": "json", "formatversion": "2", "redirects": "1"})
    data = _get_json(f"https://{lang}.wikipedia.org/w/api.php?{q}")
    pages = (data.get("query") or {}).get("pages") or []
    return pages[0].get("pageimage") if pages else None


def commons_info(file_name: str) -> Optional[dict]:
    q = urllib.parse.urlencode({
        "action": "query", "titles": f"File:{file_name}", "prop": "imageinfo",
        "iiprop": "url|extmetadata|mime|size", "iiurlwidth": str(THUMB_WIDTH),
        "iiextmetadatafilter": "LicenseShortName|License|LicenseUrl|Artist|NonFree",
        "format": "json", "formatversion": "2"})
    data = _get_json(f"https://commons.wikimedia.org/w/api.php?{q}")
    pages = (data.get("query") or {}).get("pages") or []
    if not pages or pages[0].get("missing"):
        return None  # e.g. a non-free file that only exists on a local wiki
    infos = pages[0].get("imageinfo") or []
    return infos[0] if infos else None


# A lead image is chosen by Wikipedia editors for the article, not for a calm
# daily app. Skip files whose names suggest violence or gore.
SENSITIVE = re.compile(r"riot|police|protest|corpse|autopsy|wound|gore|execution|massacre|beheading|injur",
                       re.IGNORECASE)


def image_from_info(info: dict) -> Tuple[Optional[dict], str]:
    """Turn Commons imageinfo into the stored image, or explain why not."""
    if SENSITIVE.search(info.get("descriptionurl") or ""):
        return None, "skipped: file name suggests a distressing image"
    if info.get("mime") not in OK_MIME:
        return None, f"unsupported type {info.get('mime')}"
    if int(info.get("width") or 0) < MIN_WIDTH:
        return None, "image too small"
    ok, short, license_url = license_ok(info.get("extmetadata") or {})
    if not ok:
        return None, f"licence not reusable with changes: {short or 'unknown'}"
    url = _strip_query(info.get("thumburl") or info.get("url") or "")
    page = info.get("descriptionurl") or ""
    if not url.startswith("https://") or not page.startswith("https://"):
        return None, "missing URLs"
    credit = clean_credit(((info.get("extmetadata") or {}).get("Artist") or {}).get("value", "")) or "Wikimedia Commons"
    image = {"url": url, "credit": credit, "license": short[:40], "page": page}
    if license_url.startswith("https://") or license_url.startswith("http://"):
        image["licenseUrl"] = license_url.replace("http://", "https://", 1)
    return image, "ok"


_STOP = {"the", "and", "for", "with", "from", "that", "this", "into", "effect", "list", "history"}


def _words(text: str) -> set:
    return {w for w in re.findall(r"[a-z0-9]+", (text or "").lower()) if len(w) > 3 and w not in _STOP}


def search_title(fact: dict) -> Optional[Tuple[str, str]]:
    """Fallback for facts that don't cite Wikipedia: search English Wikipedia for the
    fact's subject (its id words) and accept the top article only if every
    significant word of its title appears in the fact text."""
    query = (fact.get("id") or "").replace("-", " ")
    if not query:
        return None
    q = urllib.parse.urlencode({"action": "query", "list": "search", "srsearch": query, "srlimit": "1",
                                "format": "json", "formatversion": "2"})
    hits = ((_get_json(f"https://en.wikipedia.org/w/api.php?{q}").get("query") or {}).get("search") or [])
    if not hits:
        return None
    title = hits[0].get("title", "")
    title_words = _words(title)
    if not title_words or not title_words <= _words(fact.get("fact", "")):
        return None
    return "en", title


def find_image(fact: dict) -> Tuple[Optional[dict], str]:
    """Photo for the first cited Wikipedia page that has a reusable lead image,
    else for a Wikipedia article about the fact's subject (search fallback)."""
    notes = []
    pages = [p for p in (wiki_title_from_url(s.get("url", "")) for s in fact.get("sources") or []) if p]
    if not pages:
        try:
            found = search_title(fact)
        except Exception as e:
            found = None
            notes.append(f"search failed: {type(e).__name__}")
        if found:
            pages = [found]
        else:
            notes.append("no Wikipedia source or matching article")
    for page in pages:
        lang, title = page
        try:
            name = page_image_name(lang, title)
            if not name:
                notes.append(f"{title}: no lead image")
                continue
            info = commons_info(name)
            if not info:
                notes.append(f"{name}: not on Commons")
                continue
            image, note = image_from_info(info)
            if image:
                return image, "ok"
            notes.append(f"{name}: {note}")
        except Exception as e:  # network or JSON trouble: try the next source
            notes.append(f"{title}: {type(e).__name__}")
    return None, "; ".join(notes) or "no photo"
