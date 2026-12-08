@extends('layouts.admin')

@section('content')
<div class="container">
    <div class="d-flex justify-content-between align-items-center mb-4">
        <h1>Preguntas Frecuentes</h1>
        <a href="{{ url('/admin/preguntas-frecuentes/crear') }}" class="btn btn-primary">Nueva Pregunta</a>
    </div>

    @if(session('success'))
        <div class="alert alert-success">{{ session('success') }}</div>
    @endif

    @if($faqs->isEmpty())
        <div class="alert alert-light border">Aún no hay preguntas frecuentes. Crea la primera para que aparezca en el home y en /preguntas-frecuentes.</div>
    @endif

    <div class="card">
        <div class="table-responsive">
            <table class="table mb-0 align-middle">
                <thead>
                    <tr>
                        <th style="width: 70px;">Orden</th>
                        <th>Pregunta</th>
                        <th style="width: 100px;">Estado</th>
                        <th style="width: 210px;">Acciones</th>
                    </tr>
                </thead>
                <tbody>
                    @forelse($faqs as $faq)
                    <tr>
                        <td>{{ $faq->order }}</td>
                        <td>{{ $faq->question }}</td>
                        <td>
                            @if($faq->is_active)
                                <span class="badge bg-success">Activa</span>
                            @else
                                <span class="badge bg-secondary">Inactiva</span>
                            @endif
                        </td>
                        <td>
                            <a href="{{ url('/admin/preguntas-frecuentes/' . $faq->id . '/editar') }}" class="btn btn-sm btn-warning">Editar</a>
                            <form action="{{ url('/admin/preguntas-frecuentes/' . $faq->id) }}" method="POST" style="display:inline">
                                @csrf
                                @method('DELETE')
                                <button type="submit" class="btn btn-sm btn-danger" data-confirm="¿Eliminar esta pregunta?">Eliminar</button>
                            </form>
                        </td>
                    </tr>
                    @empty
                    @endforelse
                </tbody>
            </table>
        </div>
    </div>
    <div class="mt-3">
        {{ $faqs->links() }}
    </div>
</div>
@endsection
