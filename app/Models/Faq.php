<?php

namespace App\Models;

use App\Support\SanitizesHtml;
use Illuminate\Database\Eloquent\Factories\HasFactory;

/**
 * Pregunta frecuente administrada desde /admin/preguntas-frecuentes.
 *
 * `content` es la RESPUESTA de la pregunta: se reutiliza el trait
 * SanitizesHtml (mutadora + rendered_content) igual que Post y Page,
 * de modo que el HTML se purifica al guardar y también al leer.
 */
class Faq extends Model
{
    use HasFactory, SanitizesHtml;

    protected $fillable = [
        'question', 'content', 'order', 'is_active',
    ];

    protected $casts = [
        'is_active' => 'boolean',
        'order' => 'integer',
    ];
}
