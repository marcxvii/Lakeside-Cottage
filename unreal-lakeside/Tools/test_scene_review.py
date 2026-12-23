"""Offline regression checks. No editor or save data needed."""
import unittest
from unittest.mock import patch

import scene_review as review


def actor(name, x, z):
    return dict(id=name + "_0", label=name, pivot=[x, 0, 999],
                center=[x, 0, z], half=[10, 10, 5])


class Geometry(unittest.TestCase):
    def setUp(self):
        self.actors = [actor("desk", 0, 10), actor("floor", 0, 0), actor("chair", 5, 10)]

    def test_contact_ignores_pivot(self):
        self.assertEqual(review.placement(self.actors, "desk", "floor", [], 1)["review"], [])

    def test_gap_sign(self):
        for z, gap in [(13, 3), (7, -3)]:
            self.actors[0] = actor("desk", 0, z)
            result = review.placement(self.actors, "desk", "floor", [], 1)
            self.assertEqual(result["gap_cm"], gap)
            self.assertTrue(result["review"])

    def test_horizontal_miss(self):
        self.actors[0] = actor("desk", 25, 10)
        self.assertTrue(review.placement(self.actors, "desk", "floor", [], 1)["review"])

    def test_neighbor(self):
        result = review.placement(self.actors, "desk", "floor", ["chair"], 1)
        self.assertIn("possible overlap", result["review"][0])

    def test_label_ambiguity(self):
        with self.assertRaises(ValueError):
            review.choose(self.actors * 2, "desk")

    def test_invalid_bounds(self):
        with self.assertRaises(ValueError):
            review.box(actor("desk", float("nan"), 1))

    @patch.object(review, "metrics", return_value=(34, 88, 280))
    def test_route(self, _):
        points = [(0, 0, 0), (280, 0, 0), (280, 280, 0)]
        result = review.route(points, 60, 210)
        self.assertEqual(result["nominal_seconds"], 2)
        self.assertEqual(result["spare_width_cm"], -8)
        self.assertTrue(result["review"])
        self.assertTrue(review.route(points, 100, 170)["review"])
        self.assertFalse(review.route(points, 100, 210)["review"])
        with self.assertRaises(ValueError):
            review.route(points[:1], 100, 210)


if __name__ == "__main__":
    unittest.main()
