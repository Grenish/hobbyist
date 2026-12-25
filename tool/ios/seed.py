"""Prints a save file for the simulator tests: three perfect days, an empty
today, and a reminder five minutes from now that is still switched off."""

import json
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
print(
    json.dumps(
        {
            "version": 1,
            "onboarded": True,
            "startedOn": f"{now - timedelta(days=3):%Y-%m-%d}",
            "habits": [{"id": i, "name": n, "icon": c} for i, n, c in habits],
            "logs": {
                f"{now - timedelta(days=d):%Y-%m-%d}": {
                    "marks": {i: True for i, _, _ in habits}
                }
                for d in (1, 2, 3)
            },
            "reviews": {},
            "commitments": {},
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
