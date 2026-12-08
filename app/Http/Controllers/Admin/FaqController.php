<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Faq;
use App\Support\Audit;
use Illuminate\Http\Request;

class FaqController extends Controller
{
    public function index()
    {
        $faqs = Faq::orderBy('order')->orderBy('id')->paginate(10);

        return view('admin.faqs.index', compact('faqs'));
    }

    public function create()
    {
        return view('admin.faqs.create');
    }

    public function store(Request $request)
    {
        $data = $this->validated($request);

        $faq = Faq::create($data);
        Audit::log('faq.created', Faq::class, $faq->id, 'Pregunta frecuente creada');

        return redirect('/admin/preguntas-frecuentes')->with('success', 'Pregunta creada correctamente.');
    }

    public function edit(Faq $faq)
    {
        return view('admin.faqs.edit', compact('faq'));
    }

    public function update(Request $request, Faq $faq)
    {
        $data = $this->validated($request);

        $faq->update($data);
        Audit::log('faq.updated', Faq::class, $faq->id, 'Pregunta frecuente actualizada');

        return redirect('/admin/preguntas-frecuentes')->with('success', 'Pregunta actualizada correctamente.');
    }

    public function destroy(Faq $faq)
    {
        Audit::log('faq.deleted', Faq::class, $faq->id, 'Pregunta frecuente eliminada');
        $faq->delete();

        return redirect('/admin/preguntas-frecuentes')->with('success', 'Pregunta eliminada correctamente.');
    }

    /**
     * `content` es la respuesta (sanitizada por el trait SanitizesHtml del
     * modelo). `is_active` se lee como booleano: ausente (checkbox desmarcado
     * en el form) o "0" = inactiva; "1" = activa.
     */
    private function validated(Request $request): array
    {
        $data = $request->validate([
            'question' => 'required|max:255',
            'content' => 'required|string|max:20000',
            'order' => 'nullable|integer|min:0',
        ]);

        $data['is_active'] = $request->boolean('is_active');

        return $data;
    }
}
