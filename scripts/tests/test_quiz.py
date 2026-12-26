import json
import os
import tempfile
import types
import unittest
from unittest import mock

import generate_facts as g
import quiz_facts as qf
import validate_facts as v
from tests.helpers import make_data, make_fact, write_facts_file

GOOD = {"question": "How many hearts does an octopus have?", "choices": ["One", "Two", "Three"], "answer": 2}
FACT = "Octopuses have three hearts: two pump blood to the gills and one to the body."
QUOTE = "An octopus has three hearts."


def reply(payload):
    """A fake chat response carrying `payload` as JSON content."""
    msg = types.SimpleNamespace(content=json.dumps(payload))
    return types.SimpleNamespace(choices=[types.SimpleNamespace(message=msg)])


class ValidatorQuizTests(unittest.TestCase):
    def errors(self, **change):
        return v.quiz_errors({**GOOD, **change})

    def test_good_quiz(self):
        self.assertEqual(self.errors(), [])

    def test_needs_three_choices(self):
        self.assertTrue(self.errors(choices=["One", "Two"]))

    def test_choice_length_limit(self):
        self.assertTrue(self.errors(choices=["One", "Two", "x" * 25]))
        self.assertEqual(self.errors(choices=["One", "Two", "x" * 24]), [])

    def test_no_sentence_choices(self):
        self.assertTrue(self.errors(choices=["One", "Two", "It has three."]))

    def test_choices_must_differ(self):
        self.assertTrue(self.errors(choices=["Three", "Two", "three"]))

    def test_answer_range_and_type(self):
        self.assertTrue(self.errors(answer=3))
        self.assertTrue(self.errors(answer=True))

    def test_question_needs_question_mark(self):
        self.assertTrue(self.errors(question="How many hearts does an octopus have"))

    def test_question_must_stand_on_its_own(self):
        self.assertTrue(self.errors(question="How many hearts?"))         # no subject, too short
        self.assertTrue(self.errors(question="Who described the effect first?"))  # 5 words
        self.assertEqual(self.errors(question="Who first described the Dunning-Kruger effect?"), [])

    def test_fact_level_fields(self):
        data = make_data([make_fact("a", quiz=GOOD, quizChecked="2026-12-03")])
        self.assertEqual(v.validate(data), [])
        bad = make_data([make_fact("a", quiz={**GOOD, "answer": 5}, quizChecked="03/12/2026")])
        self.assertEqual(len(v.validate(bad)), 2)


class QuizCodeCheckTests(unittest.TestCase):
    def test_answer_words_must_be_supported(self):
        self.assertTrue(g.quiz_code_check(GOOD, FACT, QUOTE)[0])
        wrong = {**GOOD, "choices": ["One", "Two", "Eight"]}
        self.assertFalse(g.quiz_code_check(wrong, FACT, QUOTE)[0])

    def test_numbers_must_match_exactly(self):
        quiz = {"question": "How many times a year is the Empire State Building hit by lightning?", "choices": ["2", "23", "230"], "answer": 1}
        self.assertTrue(g.quiz_code_check(quiz, "It is hit about 23 times a year.", "")[0])
        self.assertFalse(g.quiz_code_check({**quiz, "answer": 2}, "It is hit about 23 times a year.", "")[0])

    def test_numbers_with_commas(self):
        quiz = {"question": "Below what depth does sunlight vanish in the ocean?", "choices": ["100 m", "1,000 m", "10 km"], "answer": 1}
        self.assertTrue(g.quiz_code_check(quiz, "Below 1000 m, sunlight vanishes.", "")[0])

    def test_invalid_shape_is_rejected_first(self):
        self.assertFalse(g.quiz_code_check({**GOOD, "choices": ["One", "Two"]}, FACT, QUOTE)[0])


class MakeQuizTests(unittest.TestCase):
    def client(self, *payloads):
        calls = iter(payloads)
        return mock.Mock(**{"chat.completions.create.side_effect": lambda **_k: reply(next(calls))})

    def test_passes_when_blind_check_agrees(self):
        quiz, note = g.make_quiz(self.client(GOOD, {"answer": 2, "ambiguous": False, "standalone": True}), FACT, QUOTE)
        self.assertEqual(quiz, GOOD)
        self.assertEqual(note, "ok")

    def test_rejected_when_not_standalone(self):
        verdict = {"answer": 2, "ambiguous": False, "standalone": False}
        quiz, note = g.make_quiz(self.client(GOOD, verdict, GOOD, verdict), FACT, QUOTE)
        self.assertIsNone(quiz)
        self.assertIn("not clear on its own", note)

    def test_rejected_when_blind_check_disagrees(self):
        verdict = {"answer": 1, "ambiguous": False, "standalone": True}
        quiz, note = g.make_quiz(self.client(GOOD, verdict, GOOD, verdict), FACT, QUOTE)
        self.assertIsNone(quiz)
        self.assertIn("blind check", note)

    def test_rejected_when_ambiguous(self):
        verdict = {"answer": 2, "ambiguous": True, "standalone": True}
        quiz, _ = g.make_quiz(self.client(GOOD, verdict, GOOD, verdict), FACT, QUOTE)
        self.assertIsNone(quiz)

    def test_code_check_runs_before_the_blind_check(self):
        bad = {**GOOD, "choices": ["One", "Two", "Nine"]}
        client = self.client(bad, bad)  # both tries fail the code check: no verify calls
        quiz, note = g.make_quiz(client, FACT, QUOTE)
        self.assertIsNone(quiz)
        self.assertEqual(client.chat.completions.create.call_count, 2)

    def test_retry_is_told_why_and_can_succeed(self):
        bad = {**GOOD, "question": "How many hearts?"}
        client = self.client(bad, GOOD, {"answer": 2, "ambiguous": False, "standalone": True})
        quiz, note = g.make_quiz(client, FACT, QUOTE)
        self.assertEqual(quiz, GOOD)
        retry_messages = client.chat.completions.create.call_args_list[1].kwargs["messages"]
        self.assertIn("REJECTED", retry_messages[1]["content"])

    def test_attach_quiz_records_the_attempt_even_on_failure(self):
        fact = make_fact("a", fact=FACT, sourceQuote=QUOTE)
        with mock.patch.object(g, "make_quiz", lambda *_a, **_k: (None, "quiz rejected: x")):
            g.attach_quiz(object(), fact)
            g.attach_quiz(object(), fact)
        self.assertNotIn("quiz", fact)
        self.assertRegex(fact["quizChecked"], r"^\d{4}-\d{2}-\d{2}$")
        self.assertEqual(fact["quizAttempts"], 2)


class GeneratorLengthTests(unittest.TestCase):
    def test_long_drafts_are_rejected_and_model_quizzes_dropped(self):
        long_fact = make_fact("long", fact="x" * (g.MAX_FACT_CHARS + 1))
        short_fact = make_fact("short", fact="A short fact.", quiz=GOOD)
        for fact, expect in ((long_fact, None), (short_fact, "short")):
            client = mock.Mock(**{"chat.completions.create.return_value": reply(fact)})
            got = g.generate_candidate(client, "space-physics", "Space", [])
            self.assertEqual(got["id"] if got else None, expect)
            if got:
                self.assertNotIn("quiz", got)


class QuizModeTests(unittest.TestCase):
    def setUp(self):
        facts = [make_fact("no-quote"), make_fact("with-quote", sourceQuote=QUOTE, fact=FACT),
                 make_fact("done", quizChecked="2026-12-01", quizAttempts=3),
                 make_fact("has-quiz", quiz=GOOD, quizChecked="2026-12-01", quizAttempts=1)]
        self.path = write_facts_file(make_data(facts))
        out = tempfile.NamedTemporaryFile("w", delete=False)
        out.close()
        def no_network(*_a, **_k):
            raise AssertionError("tests must not call the model")
        for p in (mock.patch.object(g, "FACTS_FILE", self.path), mock.patch.object(g, "API_KEY", "k"),
                  mock.patch.dict(os.environ, {"GITHUB_OUTPUT": out.name}),
                  mock.patch.object(g, "make_quiz", no_network),
                  # In a 4-fact pool every fact shows within a week; these tests are about the cap.
                  mock.patch.object(qf, "SOON_DAYS", 0)):
            p.start()
            self.addCleanup(p.stop)

    def test_pick_order_and_limit(self):
        with open(self.path) as fh:
            facts = json.load(fh)["delivered"]
        self.assertEqual([f["id"] for f in qf.pick_facts(facts, 5, horizon_days=0)], ["with-quote", "no-quote"])
        self.assertEqual(len(qf.pick_facts(facts, 1)), 1)

    def test_failed_facts_are_retried_on_later_days_only(self):
        tried_today = make_fact("t", quizChecked="2026-12-03", quizAttempts=1)
        tried_before = make_fact("b", quizChecked="2026-12-02", quizAttempts=2)
        legacy = make_fact("l", quizChecked="2026-12-01")  # before quizAttempts existed: counts as 1
        picked = [f["id"] for f in qf.pick_facts([tried_today, tried_before, legacy], 5, today="2026-12-03",
                                                  horizon_days=0)]
        self.assertEqual(picked, ["l", "b"])

    def test_run_adds_quiz_and_never_touches_fact_text(self):
        def fake_make(_client, fact_text, quote):
            return (GOOD, "ok") if quote else (None, "quiz rejected: no quote")
        with mock.patch.object(g, "make_quiz", fake_make):
            qf.main([])
        with open(self.path) as fh:
            data = json.load(fh)
        by_id = {f["id"]: f for f in data["delivered"]}
        self.assertEqual(by_id["with-quote"]["quiz"], GOOD)
        self.assertEqual(by_id["with-quote"]["fact"], FACT)
        self.assertNotIn("quiz", by_id["no-quote"])
        self.assertIn("quizChecked", by_id["no-quote"])
        self.assertEqual(by_id["done"]["quizChecked"], "2026-12-01")
        self.assertEqual(by_id["with-quote"]["quizAttempts"], 1)
        self.assertEqual(data["version"], 2)

    def test_nothing_due_is_a_quiet_success(self):
        data = make_data([make_fact("done", quizChecked="2026-12-01", quizAttempts=3)])
        with mock.patch.object(g, "FACTS_FILE", write_facts_file(data)):
            qf.main([])  # must not raise


if __name__ == "__main__":
    unittest.main()


class UpcomingPickTests(unittest.TestCase):
    """quiz_facts.upcoming_ids must agree with DailyPick in the app."""

    def test_labelled_day_wins_and_lowest_id_breaks_ties(self):
        facts = [make_fact("b", delivered=["2026-12-05T07:00:00+08:00"]),
                 make_fact("a", delivered=["2026-12-05T07:00:00+08:00"]),
                 make_fact("u")]
        soon = qf.upcoming_ids(facts, "2026-12-05", days=1)
        self.assertEqual(soon, {"a": 0})

    def test_future_labels_are_not_released_early(self):
        facts = [make_fact("later", delivered=["2026-12-10T07:00:00+08:00"]), make_fact("u")]
        soon = qf.upcoming_ids(facts, "2026-12-05", days=3)
        self.assertEqual(soon, {"u": 0})

    def test_cycle_matches_the_app_index(self):
        # Pool sorted by (release day, id): undated first. 2026-12-05 is day 338 since
        # the anchor; 338 % 3 == 2, so the third fact in that order is today's.
        facts = [make_fact("u2"), make_fact("u1"), make_fact("old", delivered=["2026-03-23T07:00:00+08:00"])]
        soon = qf.upcoming_ids(facts, "2026-12-05", days=1)
        self.assertEqual(soon, {"old": 0})

    def test_upcoming_facts_go_first_soonest_first(self):
        facts = [make_fact("q", sourceQuote=QUOTE),
                 make_fact("d7", delivered=["2026-12-12T07:00:00+08:00"]),
                 make_fact("d2", delivered=["2026-12-07T07:00:00+08:00"]),
                 make_fact("far", delivered=["2027-02-01T07:00:00+08:00"])]
        # Pool on 12-05 is just "q" (and "far" is not released), so the cycle picks "q" every
        # unlabelled day: q (day 0), d2 (day 2), d7 (day 7), then far (outside the horizon).
        picked = [f["id"] for f in qf.pick_facts(facts, 10, today="2026-12-05")]
        self.assertEqual(picked, ["q", "d2", "d7", "far"])

    def test_soon_facts_keep_being_tried_past_the_attempt_cap(self):
        out_of_tries = {"quizChecked": "2026-12-04", "quizAttempts": g.MAX_QUIZ_ATTEMPTS}
        facts = [make_fact("soon", delivered=["2026-12-07T07:00:00+08:00"], **out_of_tries),
                 make_fact("later", delivered=["2026-12-20T07:00:00+08:00"], **out_of_tries),
                 make_fact("q", sourceQuote=QUOTE, quiz=GOOD)]
        picked = [f["id"] for f in qf.pick_facts(facts, 10, today="2026-12-05")]
        self.assertEqual(picked, ["soon"])

    def test_soon_facts_stop_at_the_validator_limit(self):
        # Dec 20: a soon fact at 10 tries got an 11th, which failed validation and
        # dropped that day's whole batch.
        at_limit = {"quizChecked": "2026-12-04", "quizAttempts": qf.MAX_SOON_ATTEMPTS}
        below = {"quizChecked": "2026-12-04", "quizAttempts": qf.MAX_SOON_ATTEMPTS - 1}
        facts = [make_fact("full", delivered=["2026-12-06T07:00:00+08:00"], **at_limit),
                 make_fact("one-left", delivered=["2026-12-07T07:00:00+08:00"], **below),
                 make_fact("q", sourceQuote=QUOTE, quiz=GOOD)]
        picked = [f["id"] for f in qf.pick_facts(facts, 10, today="2026-12-05")]
        self.assertEqual(picked, ["one-left"])

    def test_soon_facts_are_still_tried_once_a_day(self):
        tried_today = {"quizChecked": "2026-12-05", "quizAttempts": 5}
        facts = [make_fact("soon", delivered=["2026-12-06T07:00:00+08:00"], **tried_today),
                 make_fact("q", sourceQuote=QUOTE, quiz=GOOD)]
        self.assertEqual(qf.pick_facts(facts, 10, today="2026-12-05"), [])
