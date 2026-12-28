import unittest
from app.workflow import *

class WorkflowTests(unittest.TestCase):
    def test_private_before_approval(self):
        for status in (PENDING, ASSIGNED, ON_SITE, REVIEW, REWORK, REJECTED):
            self.assertFalse(is_nearby(dict(status=status,published=True,latitude=18.5,longitude=73.8),18.5,73.8))
        self.assertFalse(is_nearby(dict(status=RESOLVED,published=False,latitude=18.5,longitude=73.8),18.5,73.8))
    def test_radius(self):
        r=dict(status=RESOLVED,published=True,latitude=18.5,longitude=73.8)
        self.assertTrue(is_nearby(r,18.544,73.8))
        self.assertFalse(is_nearby(r,18.546,73.8))
        self.assertAlmostEqual(distance_km(0,179.99,0,-179.99),2.224,places=2)
    def test_gps(self):
        r=dict(latitude=18.5,longitude=73.8)
        self.assertTrue(is_on_site(r,18.501,73.8,15))
        self.assertFalse(is_on_site(r,18.502,73.8,15))
        self.assertFalse(is_on_site(r,18.5,73.8,101))
        self.assertFalse(is_on_site(r,18.5,73.8,0))
    def test_roles_and_order(self):
        r=dict(status=PENDING,assignedOfficerId="o")
        self.assertTrue(may_transition("admin","a",r,"assign"))
        self.assertFalse(may_transition("citizen","c",r,"assign"))
        self.assertFalse(may_transition("officer","o",r,"arrive"))
        r["status"]=ASSIGNED
        self.assertTrue(may_transition("officer","o",r,"arrive"))
        self.assertFalse(may_transition("officer","other",r,"arrive"))
        self.assertFalse(may_transition("officer","o",r,"submit"))
        r["status"]=ON_SITE
        self.assertTrue(may_transition("officer","o",r,"submit"))
        self.assertFalse(may_transition("admin","a",r,"approve"))
        r["status"]=REVIEW
        self.assertTrue(may_transition("admin","a",r,"approve"))
        self.assertTrue(may_transition("admin","a",r,"rework"))
        self.assertFalse(may_transition("officer","o",r,"approve"))
        r["status"]=REWORK
        self.assertTrue(may_transition("officer","o",r,"arrive"))
        r["status"]=RESOLVED
        self.assertFalse(may_transition("admin","a",r,"approve"))
    def test_missing_location(self):
        self.assertFalse(is_nearby({"published":True,"status":RESOLVED},18,73))
        self.assertFalse(is_on_site({},18,73,10))
    def test_badges(self):
        self.assertEqual(badge("citizen",60),"Area Guardian")
        self.assertEqual(badge("officer",200),"Field Champion")

if __name__=="__main__":
    unittest.main()
