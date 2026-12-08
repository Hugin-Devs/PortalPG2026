<?php

namespace Tests\Feature;

use App\Models\Faq;
use App\Models\User;
use App\Support\CacheKeys;
use Database\Seeders\PermissionSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class FaqCrudTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(PermissionSeeder::class);
        Cache::flush();
    }

    private function superadmin(): User
    {
        return User::factory()->create(['role' => 'superadmin']);
    }

    public function test_index_and_create_render_for_admin(): void
    {
        $this->actingAs($this->superadmin())->get('/admin/preguntas-frecuentes')->assertOk();
        $this->actingAs($this->superadmin())->get('/admin/preguntas-frecuentes/crear')->assertOk();
    }

    public function test_store_creates_faq_and_writes_audit(): void
    {
        $this->actingAs($this->superadmin())->post('/admin/preguntas-frecuentes', [
            'question' => '¿Cómo contacto con el portal?',
            'content' => 'Escríbenos desde la sección Contacto.',
            'order' => 1,
            'is_active' => '1',
        ])->assertRedirect('/admin/preguntas-frecuentes');

        $faq = Faq::where('question', '¿Cómo contacto con el portal?')->first();
        $this->assertNotNull($faq);
        $this->assertTrue($faq->is_active);
        $this->assertDatabaseHas('activity_logs', [
            'action' => 'faq.created',
            'entity_type' => Faq::class,
            'entity_id' => $faq->id,
        ]);
    }

    public function test_store_rejects_missing_question_and_content(): void
    {
        $this->actingAs($this->superadmin())->from('/admin/preguntas-frecuentes/crear')
            ->post('/admin/preguntas-frecuentes', ['order' => 1])
            ->assertRedirect('/admin/preguntas-frecuentes/crear')
            ->assertSessionHasErrors(['question', 'content']);

        $this->assertDatabaseCount('faqs', 0);
    }

    public function test_store_without_is_active_checkbox_creates_inactive_faq(): void
    {
        $this->actingAs($this->superadmin())->post('/admin/preguntas-frecuentes', [
            'question' => 'Pregunta oculta',
            'content' => 'Respuesta oculta',
        ])->assertRedirect('/admin/preguntas-frecuentes');

        $this->assertFalse(Faq::first()->is_active);
    }

    public function test_update_edits_faq_and_toggles_active(): void
    {
        $faq = Faq::create(['question' => 'Pregunta vieja', 'content' => 'Respuesta', 'is_active' => false]);

        $this->actingAs($this->superadmin())->put("/admin/preguntas-frecuentes/{$faq->id}", [
            'question' => 'Pregunta nueva',
            'content' => 'Respuesta nueva',
            'order' => 5,
            'is_active' => '1',
        ])->assertRedirect('/admin/preguntas-frecuentes');

        $faq->refresh();
        $this->assertSame('Pregunta nueva', $faq->question);
        $this->assertSame(5, $faq->order);
        $this->assertTrue($faq->is_active);
        $this->assertDatabaseHas('activity_logs', ['action' => 'faq.updated', 'entity_id' => $faq->id]);
    }

    public function test_destroy_removes_faq_and_writes_audit(): void
    {
        $faq = Faq::create(['question' => 'Borrar', 'content' => 'X']);

        $this->actingAs($this->superadmin())->delete("/admin/preguntas-frecuentes/{$faq->id}")
            ->assertRedirect('/admin/preguntas-frecuentes');

        $this->assertDatabaseMissing('faqs', ['id' => $faq->id]);
        $this->assertDatabaseHas('activity_logs', ['action' => 'faq.deleted', 'entity_id' => $faq->id]);
    }

    public function test_editor_cannot_access_faq_admin(): void
    {
        $editor = User::factory()->create(['role' => 'editor']);
        $faq = Faq::create(['question' => 'P', 'content' => 'C']);

        $this->actingAs($editor)->get('/admin/preguntas-frecuentes')->assertForbidden();
        $this->actingAs($editor)->post('/admin/preguntas-frecuentes', ['question' => 'X', 'content' => 'Y'])->assertForbidden();
        $this->actingAs($editor)->put("/admin/preguntas-frecuentes/{$faq->id}", ['question' => 'X', 'content' => 'Y'])->assertForbidden();
        $this->actingAs($editor)->delete("/admin/preguntas-frecuentes/{$faq->id}")->assertForbidden();
    }

    public function test_admin_role_can_manage_faqs(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);

        $this->assertTrue($admin->hasPermission('faqs.manage'));
        $this->actingAs($admin)->get('/admin/preguntas-frecuentes')->assertOk();
        $this->actingAs($admin)->post('/admin/preguntas-frecuentes', [
            'question' => 'Del admin',
            'content' => 'Respuesta',
        ])->assertRedirect('/admin/preguntas-frecuentes');

        $this->assertDatabaseHas('faqs', ['question' => 'Del admin']);
    }

    public function test_answer_html_is_sanitized_on_write_and_on_read(): void
    {
        $this->actingAs($this->superadmin())->post('/admin/preguntas-frecuentes', [
            'question' => '¿Hay XSS?',
            'content' => '<p>Hola <script>alert(1)</script><a href="javascript:alert(2)">malo</a></p>',
            'is_active' => '1',
        ]);

        $faq = Faq::first();
        $this->assertStringNotContainsString('<script>', $faq->content);
        $this->assertStringNotContainsString('javascript:', $faq->content);

        // Defensa en profundidad: también al renderizar (fila escrita por SQL
        // crudo, sin pasar por la mutadora del trait).
        DB::table('faqs')->where('id', $faq->id)
            ->update(['content' => '<img src=x onerror=alert(1)>crudo']);
        $crudo = Faq::query()->find($faq->id);
        $this->assertStringNotContainsString('<img', $crudo->rendered_content);
    }

    public function test_home_hides_faq_section_when_empty_and_shows_active_only(): void
    {
        $this->get('/')->assertOk()->assertDontSee('id="preguntas-frecuentes"', false);

        Faq::create(['question' => 'Visible', 'content' => 'Respuesta visible', 'is_active' => true]);
        Faq::create(['question' => 'Oculta', 'content' => 'Respuesta oculta', 'is_active' => false]);

        $this->get('/')->assertOk()
            ->assertSee('id="preguntas-frecuentes"', false)
            ->assertSee('Visible')
            ->assertDontSee('Oculta');
    }

    public function test_faq_page_renders_active_faqs_and_empty_state(): void
    {
        $this->get('/preguntas-frecuentes')->assertOk()->assertSee('Próximamente');

        Faq::create(['question' => 'Pregunta de la página', 'content' => 'Respuesta', 'is_active' => true]);

        $this->get('/preguntas-frecuentes')->assertOk()
            ->assertSee('Pregunta de la página')
            ->assertDontSee('Próximamente');
    }

    public function test_faq_mutations_flush_home_cache(): void
    {
        // Prime del caché del home (como lo haría la primera visita).
        Cache::remember(CacheKeys::HOME_FAQS, 60, fn () => Faq::where('is_active', true)->get());
        $this->assertTrue(Cache::has(CacheKeys::HOME_FAQS));

        $faq = Faq::create(['question' => 'Nueva', 'content' => 'X', 'is_active' => true]);
        $this->assertFalse(Cache::has(CacheKeys::HOME_FAQS), 'saved debe limpiar HOME_FAQS');

        Cache::remember(CacheKeys::HOME_FAQS, 60, fn () => Faq::where('is_active', true)->get());
        $faq->delete();
        $this->assertFalse(Cache::has(CacheKeys::HOME_FAQS), 'deleted debe limpiar HOME_FAQS');
    }
}
