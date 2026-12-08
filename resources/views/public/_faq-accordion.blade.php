{{--
    Acordeón de preguntas frecuentes (Bootstrap 5). Compartido entre la card
    del home (#preguntas-frecuentes) y la página /preguntas-frecuentes.
    Recibe: $faqs (colección activa, ya cacheada por el controller).
    La respuesta es HTML sanitizado por el trait SanitizesHtml (Faq).
--}}
@if($faqs->isNotEmpty())
<div class="accordion" id="faqAccordion">
    @foreach($faqs as $faq)
    <div class="accordion-item">
        <h2 class="accordion-header" id="faqHeading{{ $faq->id }}">
            <button class="accordion-button collapsed" type="button" data-bs-toggle="collapse"
                    data-bs-target="#faqCollapse{{ $faq->id }}" aria-expanded="false"
                    aria-controls="faqCollapse{{ $faq->id }}">
                {{ $faq->question }}
            </button>
        </h2>
        <div id="faqCollapse{{ $faq->id }}" class="accordion-collapse collapse"
             aria-labelledby="faqHeading{{ $faq->id }}" data-bs-parent="#faqAccordion">
            <div class="accordion-body">
                {!! $faq->rendered_content !!}
            </div>
        </div>
    </div>
    @endforeach
</div>
@endif
