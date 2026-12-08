#!/usr/bin/env bash
# test-faqs.sh — Preguntas Frecuentes: permiso, CRUD admin, home + página pública.
# Contrato: 44 permisos / 74 asignaciones / admin 24 / 16 módulos (ver test-settings.sh).
E2E_SUITE=faqs
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

Q1='¿Cómo contacto con el portal?'
Q2='Pregunta E2E inactiva'

echo '--- 1. Seeders: permiso faqs.manage ---'
( cd "$E2E_ROOT" && php artisan db:seed --class=PermissionSeeder --force >/dev/null 2>&1 )
c=$(sql 'SELECT COUNT(*) FROM permissions;')
check '[ "$c" = 44 ]' "44 permisos (got $c)" "permisos != 44 ($c)"
c=$(sql 'SELECT COUNT(*) FROM role_permission;')
check '[ "$c" = 74 ]' "74 asignaciones 44+24+6 (got $c)" "asignaciones != 74 ($c)"
c=$(sql "SELECT COUNT(*) FROM permissions WHERE slug='faqs.manage' AND \"group\" LIKE 'Gesti%Portal' AND module='Preguntas Frecuentes';")
check '[ "$c" = 1 ]' 'faqs.manage en Gestión Portal / Preguntas Frecuentes' "grupo/modulo incorrecto ($c)"
rc=$(sql "SELECT rp.role FROM role_permission rp JOIN permissions p ON p.id = rp.permission_id WHERE p.slug='faqs.manage' ORDER BY rp.role;" | paste -sd, -)
check '[ "$rc" = admin,superadmin ]' "reparto admin+superadmin ($rc)" "reparto inesperado: $rc"

echo '--- 2. Limpieza de fixtures previas ---'
sql "DELETE FROM faqs WHERE question IN ($(sqlv "$Q1"), '$Q2');" >/dev/null
( cd "$E2E_ROOT" && php artisan cache:clear >/dev/null 2>&1 )
c=$(sql 'SELECT COUNT(*) FROM faqs;')
check '[ "$c" = 0 ]' "tabla vacía al inicio (got $c)" "quedan $c FAQs de corridas previas"

echo '--- 3. Público sin FAQs: home sin card, página con empty state ---'
http "$E2E_BASE/"
check '[ "$HTTP_STATUS" = 200 ]' 'home 200' "home $HTTP_STATUS"
check '! grep -q "id=\"preguntas-frecuentes\"" "$HTTP_BODY"' 'home sin card FAQ' 'home pinta card sin FAQs'
check 'grep -q "footer-text\">Preguntas Frecuentes" "$HTTP_BODY"' 'footer linkea a Preguntas Frecuentes' 'falta link en footer'
http "$E2E_BASE/preguntas-frecuentes"
check '[ "$HTTP_STATUS" = 200 ]' '/preguntas-frecuentes 200' "status $HTTP_STATUS"
check 'grep -q "Próximamente" "$HTTP_BODY"' 'empty state visible' 'sin empty state'

echo '--- 4. Superadmin: crear pregunta (respuesta HTML sanitizado) ---'
login 'admin@gdc.gob.ve'
http "$E2E_BASE/admin/preguntas-frecuentes"
check '[ "$HTTP_STATUS" = 200 ]' 'index 200' "index $HTTP_STATUS"
http "$E2E_BASE/admin/preguntas-frecuentes/crear"
check '[ "$HTTP_STATUS" = 200 ]' 'form crear 200' "crear $HTTP_STATUS"
token=$(require_token "$HTTP_BODY") || exit 1
http "$E2E_BASE/admin/preguntas-frecuentes" \
  --data-urlencode "_token=$token" \
  $(utf8_field question "$Q1") \
  --data-urlencode 'content=<p>Respuesta <script>alert(1)</script>E2E.</p>' \
  --data-urlencode 'order=1' \
  --data-urlencode 'is_active=1'
check 'grep -q "Pregunta creada correctamente" "$HTTP_BODY"' 'alerta de creación' 'sin alerta de creación'
c=$(sql "SELECT COUNT(*) FROM faqs WHERE question=$(sqlv "$Q1");")
check '[ "$c" = 1 ]' "fila creada (got $c)" "no se creó la FAQ"
script_cnt=$(sql "SELECT COUNT(*) FROM faqs WHERE content LIKE '%<script>%';")
check '[ "$script_cnt" = 0 ]' 'respuesta sanitizada (sin <script>)' 'guardó <script>'
audit=$(sql "SELECT COUNT(*) FROM activity_logs WHERE action='faq.created';")
check '[ "$audit" -ge 1 ]' 'auditoría faq.created' 'sin auditoría faq.created'

echo '--- 5. Público: home muestra la card, página muestra la pregunta ---'
http "$E2E_BASE/"
check 'grep -q "id=\"preguntas-frecuentes\"" "$HTTP_BODY"' 'home con card FAQ' 'home sin card tras crear'
check "grep -q '$Q1' \"\$HTTP_BODY\"" 'home muestra la pregunta' 'home no muestra la pregunta'
http "$E2E_BASE/preguntas-frecuentes"
check "grep -q '$Q1' \"\$HTTP_BODY\"" 'página muestra la pregunta' 'página sin la pregunta'
check '! grep -q "<script>alert(1)</script>" "$HTTP_BODY"' 'sin XSS renderizado' 'script crudo en el HTML'

echo '--- 6. Editar: desactivar oculta en home (página conserva empty state) ---'
idf=$(sql "SELECT id FROM faqs WHERE question=$(sqlv "$Q1");")
http "$E2E_BASE/admin/preguntas-frecuentes/$idf/editar"
check '[ "$HTTP_STATUS" = 200 ]' 'form editar 200' "editar $HTTP_STATUS"
token=$(require_token "$HTTP_BODY") || exit 1
http "$E2E_BASE/admin/preguntas-frecuentes/$idf" \
  --data-urlencode "_token=$token" \
  --data-urlencode '_method=PUT' \
  --data-urlencode 'question=Respuesta E2E actualizada' \
  --data-urlencode 'content=Respuesta editada.' \
  --data-urlencode 'order=2' \
  --data-urlencode 'is_active=0'
check 'grep -q "Pregunta actualizada correctamente" "$HTTP_BODY"' 'alerta de edición' 'sin alerta de edición'
v=$(sql "SELECT question FROM faqs WHERE id=$idf;")
check '[ "$v" = "Respuesta E2E actualizada" ]' 'nombre actualizado' "question = $v"
a=$(sql "SELECT is_active FROM faqs WHERE id=$idf;")
check '[ "$a" = f ]' 'desactivada' "is_active = $a"
http "$E2E_BASE/"
check '! grep -q "id=\"preguntas-frecuentes\"" "$HTTP_BODY"' 'home oculta card con FAQ inactiva' 'home sigue pintando la card'
http "$E2E_BASE/preguntas-frecuentes"
check 'grep -q "Próximamente" "$HTTP_BODY"' 'página vuelve al empty state' 'página no muestra empty state'
audit=$(sql "SELECT COUNT(*) FROM activity_logs WHERE action='faq.updated';")
check '[ "$audit" -ge 1 ]' 'auditoría faq.updated' 'sin auditoría faq.updated'

echo '--- 7. Eliminar: auditoría faq.deleted y público limpio ---'
http "$E2E_BASE/admin/preguntas-frecuentes"
token=$(require_token "$HTTP_BODY") || exit 1
http "$E2E_BASE/admin/preguntas-frecuentes/$idf" \
  --data-urlencode "_token=$token" \
  --data-urlencode '_method=DELETE'
check 'grep -q "Pregunta eliminada correctamente" "$HTTP_BODY"' 'alerta de eliminación' 'sin alerta de eliminación'
c=$(sql "SELECT COUNT(*) FROM faqs;")
check '[ "$c" = 0 ]' "tabla vacía tras delete (got $c)" "quedan $c filas"
audit=$(sql "SELECT COUNT(*) FROM activity_logs WHERE action='faq.deleted';")
check '[ "$audit" -ge 1 ]' 'auditoría faq.deleted' 'sin auditoría faq.deleted'
http "$E2E_BASE/"
check '! grep -q "id=\"preguntas-frecuentes\"" "$HTTP_BODY"' 'home limpio tras delete' 'home pinta card tras delete'

echo '--- 8. Permisos: admin sí, editor 403 ---'
login 'admin2@gdc.gob.ve'
http "$E2E_BASE/admin/preguntas-frecuentes"
check '[ "$HTTP_STATUS" = 200 ]' 'rol admin -> 200' "admin obtuvo $HTTP_STATUS"
check 'grep -q "Preguntas Frecuentes" "$HTTP_BODY"' 'item sidebar para admin' 'sidebar sin item para admin'
login 'editor@gdc.gob.ve'
http "$E2E_BASE/admin/preguntas-frecuentes"
check '[ "$HTTP_STATUS" = 403 ]' 'editor -> 403' "editor obtuvo $HTTP_STATUS (esperado 403)"
http "$E2E_BASE/admin/preguntas-frecuentes/crear"
check '[ "$HTTP_STATUS" = 403 ]' 'editor crear -> 403' "editor crear obtuvo $HTTP_STATUS"
login 'admin@gdc.gob.ve'
http "$E2E_BASE/admin"
check 'grep -q "/admin/preguntas-frecuentes" "$HTTP_BODY"' 'superadmin ve item sidebar' 'superadmin sin item'

echo '--- 9. Smoke ---'
for p in / /noticias /contacto /preguntas-frecuentes; do
  http "$E2E_BASE$p"
  check '[ "$HTTP_STATUS" = 200 ]' "$p 200" "$p $HTTP_STATUS"
done

summary 'FAQS'
