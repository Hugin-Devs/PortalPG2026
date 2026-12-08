<?php

namespace App\Http\Controllers\Public;

use App\Http\Controllers\Controller;
use App\Models\Category;
use App\Models\DailyVisit;
use App\Models\Faq;
use App\Models\Post;
use App\Models\Video;
use App\Support\CacheKeys;
use Illuminate\Support\Facades\Cache;

class HomeController extends Controller
{
    public function index()
    {
        $ttl = CacheKeys::ttl();

        $seo = [
            'title' => 'Inicio',
            'description' => 'Portal institucional del Gobierno de Distrito Capital. Noticias, gacetas oficiales, entes afiliados e información de contacto.',
            'url' => route('home'),
        ];

        $featuredPosts = Cache::remember(CacheKeys::HOME_FEATURED, $ttl, fn () => Post::with('category', 'postMedia.video')
            ->where('is_featured', true)
            ->live()
            ->recent()
            ->take(3)
            ->get());

        $latestPosts = Cache::remember(CacheKeys::HOME_LATEST, $ttl, fn () => Post::with('category', 'postMedia.video')
            ->live()
            ->recent()
            ->take(4)
            ->get());

        $categories = Cache::remember(CacheKeys::HOME_CATEGORIES, $ttl, fn () => Category::where('is_active', true)
            ->orderBy('order')
            ->get());

        $mostRead = Cache::remember(CacheKeys::HOME_MOST_READ, $ttl, fn () => Post::live()
            ->orderBy('views', 'desc')
            ->take(5)
            ->get());

        $videos = Cache::remember(CacheKeys::HOME_VIDEOS, $ttl, fn () => Video::where('is_featured', true)->get());

        // Preguntas frecuentes activas. La card del home no se pinta si la
        // colección está vacía; FaqObserver la invalida ante cualquier cambio.
        $faqs = Cache::remember(
            CacheKeys::HOME_FAQS,
            $ttl,
            fn () => Faq::where('is_active', true)->orderBy('order')->orderBy('id')->get()
        );

        // Contador público de visitas del portal. Se consulta directo (la tabla
        // guarda una fila por día, el SUM es trivial) para que el número esté
        // siempre fresco; no pasa por el caché del home.
        $visitsTotal = DailyVisit::total();

        return view('public.home', compact(
            'featuredPosts', 'latestPosts', 'categories', 'mostRead', 'videos', 'faqs', 'seo', 'visitsTotal'
        ));
    }
}
