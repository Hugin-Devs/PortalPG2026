<?php

namespace App\Http\Controllers\Public;

use App\Http\Controllers\Controller;
use App\Models\Faq;
use App\Support\CacheKeys;
use Illuminate\Support\Facades\Cache;

class FaqPageController extends Controller
{
    public function index()
    {
        $seo = [
            'title' => 'Preguntas Frecuentes',
            'description' => 'Preguntas frecuentes del Gobierno de Distrito Capital: consultas, trámites y servicios al ciudadano.',
            'url' => route('faq.index'),
        ];

        // Misma caché que la card del home (FaqObserver la invalida).
        $faqs = Cache::remember(
            CacheKeys::HOME_FAQS,
            CacheKeys::ttl(),
            fn () => Faq::where('is_active', true)->orderBy('order')->orderBy('id')->get()
        );

        return view('public.faqs', compact('faqs', 'seo'));
    }
}
