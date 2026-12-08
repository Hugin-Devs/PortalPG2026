@extends('layouts.admin')

@section('content')
<div class="container">
    <h1 class="mb-4">Nueva Pregunta Frecuente</h1>

    <div class="card">
        <div class="card-body">
            <form action="{{ url('/admin/preguntas-frecuentes') }}" method="POST">
                @csrf
                <div class="mb-3">
                    <label class="form-label">Pregunta</label>
                    <input type="text" name="question" class="form-control" maxlength="255" value="{{ old('question') }}" required>
                    @error('question')<div class="text-danger small mt-1">{{ $message }}</div>@enderror
                </div>
                <div class="mb-3">
                    <label class="form-label">Respuesta</label>
                    <textarea name="content" class="form-control" rows="8" required>{{ old('content') }}</textarea>
                    <div class="form-text">Se admite texto plano (los saltos de línea se respetan) y HTML básico (enlaces, listas, negritas). Las imágenes no están permitidas.</div>
                    @error('content')<div class="text-danger small mt-1">{{ $message }}</div>@enderror
                </div>
                <div class="row g-3 mb-3">
                    <div class="col-auto">
                        <label class="form-label">Orden</label>
                        <input type="number" name="order" class="form-control" min="0" value="{{ old('order', 0) }}">
                        <div class="form-text">Menor número = aparece primero.</div>
                        @error('order')<div class="text-danger small mt-1">{{ $message }}</div>@enderror
                    </div>
                    <div class="col-auto d-flex align-items-end pb-3">
                        <div class="form-check">
                            <input type="checkbox" name="is_active" id="is_active" class="form-check-input" {{ old('is_active', 1) ? 'checked' : '' }}>
                            <label class="form-check-label" for="is_active">Visible (activa)</label>
                        </div>
                    </div>
                </div>
                <button type="submit" class="btn btn-primary">Crear pregunta</button>
                <a href="{{ url('/admin/preguntas-frecuentes') }}" class="btn btn-secondary">Cancelar</a>
            </form>
        </div>
    </div>
</div>
@endsection
