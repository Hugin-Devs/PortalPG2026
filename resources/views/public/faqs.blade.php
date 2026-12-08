@extends('layouts.public')

@section('title', 'Preguntas Frecuentes')

@section('content')
<div class="container my-5">
    <h1 class="text-primary fw-bold mb-4 border-bottom border-primary pb-2">PREGUNTAS FRECUENTES</h1>

    @if($faqs->isEmpty())
        <div class="alert alert-light border">
            <p class="mb-0">Próximamente publicaremos aquí las preguntas frecuentes del portal. Si tienes dudas, puedes escribirnos desde la sección <a href="{{ route('contact.index') }}">Contacto</a>.</p>
        </div>
    @else
        @include('public._faq-accordion')
    @endif
</div>
@endsection
