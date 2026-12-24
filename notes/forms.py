from django import forms

from .models import Note


class NoteForm(forms.ModelForm):
    class Meta:
        model = Note
        fields = ["text"]
        labels = {"text": "Нова нотатка"}
        widgets = {"text": forms.TextInput(attrs={"placeholder": "Текст до 200 символів"})}
