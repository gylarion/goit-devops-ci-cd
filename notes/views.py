from django.shortcuts import redirect, render
from django.views.decorators.http import require_http_methods

from .forms import NoteForm
from .models import Note


@require_http_methods(["GET", "POST"])
def home(request):
    form = NoteForm(request.POST or None)
    if request.method == "POST" and form.is_valid():
        form.save()
        return redirect("home")
    return render(request, "notes/home.html", {"form": form, "notes": Note.objects.all()})
