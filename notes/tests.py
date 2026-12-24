from django.test import TestCase
from django.urls import reverse

from .models import Note


class NoteTests(TestCase):
    def test_home_empty(self):
        response = self.client.get(reverse("home"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Поки що немає записів.")

    def test_create_and_list_note(self):
        response = self.client.post(reverse("home"), {"text": "Тестова нотатка"}, follow=True)
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Тестова нотатка")
        self.assertEqual(Note.objects.get().text, "Тестова нотатка")

    def test_reject_empty_note(self):
        response = self.client.post(reverse("home"), {"text": ""})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(Note.objects.count(), 0)
        self.assertTrue(response.context["form"].errors)

    def test_reject_too_long_note(self):
        response = self.client.post(reverse("home"), {"text": "x" * 201})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(Note.objects.count(), 0)
        self.assertTrue(response.context["form"].errors)
