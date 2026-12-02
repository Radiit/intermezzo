import json
import os
import tempfile
import unittest
from unittest import mock

import generate_facts as g
import image_facts as imf
import images
import validate_facts as v
from tests.helpers import make_data, make_fact, write_facts_file


def meta(code, short, nonfree=None, artist="<a href='x'>Jane Doe</a>", url="https://creativecommons.org/licenses/by-sa/4.0"):
    m = {"License": {"value": code}, "LicenseShortName": {"value": short},
         "Artist": {"value": artist}, "LicenseUrl": {"value": url}}
    if nonfree is not None:
        m["NonFree"] = {"value": nonfree}
    return m


def info(**change):
    base = {"mime": "image/jpeg", "width": 1200,
            "thumburl": "https://upload.wikimedia.org/x/800px-Octopus.jpg?utm_source=commons",
            "descriptionurl": "https://commons.wikimedia.org/wiki/File:Octopus.jpg",
            "extmetadata": meta("cc-by-sa-4.0", "CC BY-SA 4.0")}
    base.update(change)
    return base


class TitleTests(unittest.TestCase):
    def test_wikipedia_urls(self):
        self.assertEqual(images.wiki_title_from_url("https://en.wikipedia.org/wiki/Octopus"), ("en", "Octopus"))
        self.assertEqual(images.wiki_title_from_url("https://en.m.wikipedia.org/wiki/Ulam_spiral#History"),
                         ("en", "Ulam spiral"))
        self.assertEqual(images.wiki_title_from_url("https://de.wikipedia.org/wiki/Krake"), ("de", "Krake"))

    def test_not_an_article(self):
        self.assertIsNone(images.wiki_title_from_url("https://en.wikipedia.org/wiki/File:Octopus.jpg"))
        self.assertIsNone(images.wiki_title_from_url("https://www.smithsonianmag.com/octopus"))
        self.assertIsNone(images.wiki_title_from_url(""))


class LicenceTests(unittest.TestCase):
    def test_reusable_licences(self):
        for code, short in (("cc-by-sa-3.0", "CC BY-SA 3.0"), ("cc-by-4.0", "CC BY 4.0"),
                            ("cc0", "CC0"), ("pd", "Public domain")):
            self.assertTrue(images.license_ok(meta(code, short))[0], short)

    def test_rejected_licences(self):
        self.assertFalse(images.license_ok(meta("cc-by-nc-sa-4.0", "CC BY-NC-SA 4.0"))[0])
        self.assertFalse(images.license_ok(meta("cc-by-nd-4.0", "CC BY-ND 4.0"))[0])
        self.assertFalse(images.license_ok(meta("cc-by-sa-4.0", "CC BY-SA 4.0", nonfree="true"))[0])
        self.assertFalse(images.license_ok(meta("", ""))[0])

    def test_credit_is_plain_and_short(self):
        self.assertEqual(images.clean_credit("<a href='u'>Jane&nbsp;Doe</a>\n (talk)"), "Jane Doe (talk)")
        self.assertLessEqual(len(images.clean_credit("x" * 200)), 80)


class ImageFromInfoTests(unittest.TestCase):
    def test_good_image(self):
        image, note = images.image_from_info(info())
        self.assertEqual(note, "ok")
        self.assertEqual(image["url"], "https://upload.wikimedia.org/x/800px-Octopus.jpg")  # query stripped
        self.assertEqual(image["credit"], "Jane Doe")
        self.assertEqual(image["license"], "CC BY-SA 4.0")
        self.assertTrue(image["licenseUrl"].startswith("https://"))
        self.assertEqual(v.image_errors(image), [])

    def test_distressing_file_names_are_skipped(self):
        riot = info(descriptionurl="https://commons.wikimedia.org/wiki/File:Police_fighting_protesters.jpg")
        image, note = images.image_from_info(riot)
        self.assertIsNone(image)
        self.assertIn("distressing", note)

    def test_rejections(self):
        self.assertIsNone(images.image_from_info(info(width=200))[0])
        self.assertIsNone(images.image_from_info(info(mime="image/gif"))[0])
        self.assertIsNone(images.image_from_info(info(extmetadata=meta("cc-by-nd-4.0", "CC BY-ND 4.0")))[0])

    def test_find_image_uses_the_first_wikipedia_source_with_a_photo(self):
        fact = make_fact("o", sources=[{"url": "https://www.smithsonianmag.com/x", "domain": "smithsonianmag.com"},
                                       {"url": "https://en.wikipedia.org/wiki/Octopus", "domain": "en.wikipedia.org"}])
        with mock.patch.object(images, "page_image_name", lambda lang, title: "Octopus.jpg"), \
             mock.patch.object(images, "commons_info", lambda name: info()):
            image, note = images.find_image(fact)
        self.assertEqual(note, "ok")
        self.assertIn("Octopus", image["url"])

    def test_find_image_without_wikipedia_source_or_match(self):
        fact = make_fact("o", sources=[{"url": "https://example.com/a", "domain": "example.com"}])
        with mock.patch.object(images, "search_title", lambda f: None):
            image, note = images.find_image(fact)
        self.assertIsNone(image)
        self.assertIn("no Wikipedia source", note)

    def test_search_fallback_needs_title_words_in_the_fact(self):
        fact = make_fact("octopus-hearts", fact="Octopuses have three hearts; the octopus is a cephalopod.",
                         sources=[{"url": "https://example.com/a", "domain": "example.com"}])
        found = {"query": {"search": [{"title": "Octopus"}]}}
        unrelated = {"query": {"search": [{"title": "Heart failure"}]}}
        with mock.patch.object(images, "_get_json", lambda url: found):
            self.assertEqual(images.search_title(fact), ("en", "Octopus"))
        with mock.patch.object(images, "_get_json", lambda url: unrelated):
            self.assertIsNone(images.search_title(fact))


class ValidatorImageTests(unittest.TestCase):
    GOOD = {"url": "https://upload.wikimedia.org/a.jpg", "credit": "Jane", "license": "CC BY 4.0",
            "page": "https://commons.wikimedia.org/wiki/File:a.jpg"}

    def test_rules(self):
        self.assertEqual(v.image_errors(self.GOOD), [])
        self.assertTrue(v.image_errors({**self.GOOD, "url": "https://example.com/a.jpg"}))
        self.assertTrue(v.image_errors({**self.GOOD, "license": "CC BY-NC 4.0"}))
        self.assertTrue(v.image_errors({**self.GOOD, "credit": ""}))
        data = make_data([make_fact("a", image=self.GOOD, imageChecked="2026-12-03")])
        self.assertEqual(v.validate(data), [])


class ImageModeTests(unittest.TestCase):
    def test_run_adds_photos_and_marks_every_fact(self):
        facts = [make_fact("wiki"), make_fact("none"), make_fact("done", imageChecked="2026-12-01")]
        path = write_facts_file(make_data(facts))
        out = tempfile.NamedTemporaryFile("w", delete=False)
        out.close()
        good = ValidatorImageTests.GOOD
        with mock.patch.object(g, "FACTS_FILE", path), mock.patch.dict(os.environ, {"GITHUB_OUTPUT": out.name}), \
             mock.patch.object(imf.time, "sleep", lambda *_: None), \
             mock.patch.object(images, "find_image", lambda f: (good, "ok") if f["id"] == "wiki" else (None, "no photo")):
            imf.main([])
        with open(path) as fh:
            data = json.load(fh)
        by_id = {f["id"]: f for f in data["delivered"]}
        self.assertEqual(by_id["wiki"]["image"], good)
        self.assertNotIn("image", by_id["none"])
        self.assertIn("imageChecked", by_id["none"])
        self.assertEqual(by_id["done"]["imageChecked"], "2026-12-01")
        self.assertEqual(by_id["wiki"]["fact"], facts[0]["fact"])
        self.assertEqual(v.validate(data), [])


if __name__ == "__main__":
    unittest.main()
