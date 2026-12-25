"""Prints a save file for the simulator tests and the README's pictures: a year
so far that ends in three perfect days, an empty today, and a reminder five
minutes from now that is still switched off."""

import json
import random
from datetime import datetime, timedelta

now = datetime.now()
soon = now + timedelta(minutes=5)
habits = [
    ("exercise", "Exercise", "exercise"),
    ("skill", "Skill (1 hr)", "skill"),
    ("reading", "Reading (30 min)", "book"),
    ("money", "Money tracked", "money"),
    ("business", "Business (30 min)", "business"),
]
started = datetime(now.year, 1, 1) if now.timetuple().tm_yday > 60 else now - timedelta(60)
days = (now - started).days
dice = random.Random(7)
# How likely each habit is, on the first day and today.
odds = [(0.55, 0.9), (0.45, 0.8), (0.6, 0.95), (0.7, 0.97), (0.3, 0.7)]


def marks(ago):
    """What was ticked that day. It gets better over the year."""
    way = 1 - ago / days
    return {
        habit[0]: ago <= 3 or dice.random() < low + (high - low) * way
        for habit, (low, high) in zip(habits, odds)
    }


last_sunday = now - timedelta(days=now.isoweekday() % 7 or 7)
wins = [
    "Trained four times and slept early",
    "Finished the pricing page",
    "Read two books this month",
    "First paying customer",
]
misses = ["Too much phone after dinner", "Skipped two mornings", "Said yes to everything"]
print(
    json.dumps(
        {
            "version": 1,
            "onboarded": True,
            "startedOn": f"{started:%Y-%m-%d}",
            "habits": [{"id": i, "name": n, "icon": c} for i, n, c in habits],
            "logs": {
                f"{now - timedelta(days=d):%Y-%m-%d}": {"marks": marks(d)}
                for d in range(1, days + 1)
            },
            "reviews": {
                f"{last_sunday - timedelta(weeks=w):%Y-%m-%d}": {
                    "done": True,
                    "saved": 40 + 15 * (w * 7 % 5),
                    "win": wins[w % 4],
                    "wrong": misses[w % 3],
                }
                for w in range(days // 7)
                if w % 6 != 4
            },
            "commitments": {"1": "Ten minutes counts, even on the worst days."},
            "reminders": [
                {
                    "id": 0,
                    "kind": "habit",
                    "habit": "reading",
                    "hour": soon.hour,
                    "minute": soon.minute,
                    "days": [1, 2, 3, 4, 5, 6, 7],
                    "message": "One chapter before bed",
                    "on": False,
                }
            ],
            "currency": "$",
            "look": "system",
        }
    )
)
