import unittest
from datetime import datetime, timedelta

import generate_facts as g
from tests.helpers import TZ, iso, make_fact


class ReleaseSlotsTests(unittest.TestCase):
    def test_empty_pool_starts_tomorrow_at_release_hour(self):
        now = datetime(2026, 12, 1, 15, 0, tzinfo=TZ)
        slots = g.release_slots([], 3, now)
        self.assertEqual(slots[0], datetime(2026, 12, 2, g.RELEASE_HOUR, 0, tzinfo=TZ))
        self.assertEqual([s.day for s in slots], [2, 3, 4])

    def test_continues_after_last_scheduled_fact(self):
        now = datetime(2026, 12, 1, 15, 0, tzinfo=TZ)
        existing = [make_fact("a", delivered=["2026-12-10T07:00:00+08:00"])]
        slots = g.release_slots(existing, 2, now)
        self.assertEqual(slots[0].day, 11)
        self.assertEqual(slots[1].day, 12)

    def test_never_schedules_in_the_past(self):
        now = datetime(2026, 12, 1, 15, 0, tzinfo=TZ)
        existing = [make_fact("a", delivered=["2026-03-23T07:00:00+08:00"])]
        slots = g.release_slots(existing, 1, now)
        self.assertGreater(slots[0], now)

    def test_zero_count_gives_no_slots(self):
        self.assertEqual(g.release_slots([], 0, datetime.now(TZ)), [])


if __name__ == "__main__":
    unittest.main()
