---
slug: privacidad
title: Política de privacidad y proveedores en otros países
cat: Privacidad
grp: para_abogada
status: pendiente_revision
version: v1 · 2026-12-03
order: 8
jur: Latinoamérica
jur_pending: Estados Unidos, Canadá, España
sent_at: 2026-12-03
reviewer: Abogada
approved_at: 
approved_by: 
---
## @summary
Quién recibe datos (Supabase, PayPal, OpenAI, Replicate, YouTube, Spotify, GitHub), lo que falta en la política actual y cláusulas propuestas.
## @body
## PARTE 3. Privacidad y proveedores en otros países
La abogada pidió revisar la base legal para tratar datos en otros países y sugirió comparar con las políticas de apps parecidas, para inspirarse sin copiar. La política actual está en la app (fecha 30 de noviembre de 2026); aquí va lo que dice y lo que falta.
### 3.1 Quién recibe datos y para qué

| Proveedor | Qué recibe | Para qué | País | Está en la política |
|---|---|---|---|---|
| Supabase | Cuenta, correo, perfil, historias, comentarios, mensajes, progreso, pagos | Base de datos y archivos de la app | Estados Unidos (Oregón, región us-west-2) | Sí |
| PayPal | Datos de pago, directamente de la persona | Cobros | Según PayPal | Sí |
| OpenAI | Capítulos enviados a revisión e imágenes subidas | Moderación automática | Estados Unidos y otros | Sí |
| Replicate | Texto del capítulo, descripciones, notas privadas y lo que se pide | Asistente Auri y novela visual (fondos, escenas, sprites) | Estados Unidos y otros | Sí |
| YouTube y Spotify | Dirección IP de quien reproduce | Música en capítulos | Según el proveedor | Sí |
| GitHub Pages | Dirección IP y datos técnicos de visitas | Alojar la página de la app | Estados Unidos | **No** |
| Servicio de imágenes de portadas (hoy externo) | Las portadas subidas | Mostrar imágenes | Según el proveedor | **No** (se planea mover a Supabase) |
| Venice.ai (futuro) | Texto e imágenes de libros +18 | IA para libros +18 | Por confirmar | **No** (aparte) |

### 3.2 Lo que falta en la política actual
1. **Base legal para tratar datos fuera del país.** Hoy dice "al usar Auri aceptas que tus datos se traten fuera de tu país". La abogada debe decir si eso basta o si se necesita consentimiento más explícito o cláusulas con cada proveedor.
2. **Proveedores no mencionados:** GitHub Pages (alojamiento de la página) y el servicio externo de portadas, mientras no se muevan a Supabase.
3. **Cuánto tiempo se guardan los datos.** Solo se dice que se guardan mientras exista la cuenta. Falta un plazo para copias de seguridad, registros técnicos y datos de cuentas cerradas.
4. **Afirmación de "no se usan para entrenar modelos".** Aparece para la moderación con OpenAI, y para Replicate no se dice nada igual. Hay que confirmar las condiciones reales de cada proveedor antes de prometerlo.
5. **Qué pasa si hay una filtración de datos.** No hay un procedimiento escrito (a quién se avisa, cuándo, cómo).
6. **Datos de menores.** Se tratan igual que los de adultos, salvo los mensajes. Falta decidir si se necesita algo adicional por la edad (ver Parte 2, M1).
7. **Quién del equipo ve qué.** La dueña ve datos de uso de IA y pagos; moderación ve reportes y comentarios ocultos. Falta una regla escrita de acceso mínimo y confidencialidad para el equipo.
8. **Derechos de las personas.** Se puede exportar y eliminar la cuenta desde Ajustes, y pedir acceso o corrección por correo. Falta definir cómo se verifica que quien lo pide es la persona dueña de la cuenta.
9. **IA de Venice (futuro).** Antes de activarla hay que sumarla a la política: qué recibe, en qué país, solo para libros +18 y cuentas adultas.
### 3.3 Cláusulas propuestas para añadir (borrador)
> **Proveedores.** Para que Auri funcione usamos servicios de otras empresas: Supabase (base de datos y archivos), GitHub (alojamiento de la página), PayPal (pagos), OpenAI (moderación automática), Replicate (funciones de IA) y, si lo usas, YouTube o Spotify (música). Cada uno recibe solo lo necesario para su función y aplica su propia política de privacidad. Pueden estar en Estados Unidos u otros países.
> **Cuánto tiempo guardamos tus datos.** Mientras tengas tu cuenta. Al eliminarla, se borran tus datos en un plazo de [30] días, salvo los registros de pagos sin identificar, que se conservan [el tiempo que exija la ley], y las copias de seguridad, que se sobrescriben en un plazo de [60] días.
> **Si hay un problema de seguridad.** Si ocurre un incidente que ponga en riesgo tus datos, te avisaremos dentro de la app y por correo lo antes posible, y diremos qué pasó y qué puedes hacer.
> **Equipo.** Las personas del equipo solo acceden a la información que necesitan para moderar o dar soporte, y se comprometen a mantenerla confidencial.
Los plazos entre corchetes son propuestas mías; la abogada y el contador deben fijarlos.
## @app
<ol><li><b>Dónde se guardan tus datos.</b> Tu cuenta, historias, biblioteca, personajes y ajustes se guardan en este dispositivo y en los servidores de Auri (Supabase), para que puedas entrar desde otros dispositivos y para que otras personas vean lo que publicas.</li>
<li><b>Servidores en otros países.</b> Los servidores de Supabase, que guardan tus datos, están en Estados Unidos, y los servicios externos que usa Auri (PayPal, OpenAI y Replicate) pueden tratar datos en otros países. Al usar Auri aceptas que tus datos se traten fuera de tu país.</li>
<li><b>Qué guardamos.</b> Correo, nombre de usuario, biografía, fotos que subas, tus historias y lo que haces en la app (favoritos, progreso, comentarios, likes, seguidores y mensajes). Las imágenes que subes se guardan en el almacenamiento de Auri y se pueden abrir con su enlace.</li>
<li><b>Mensajes directos.</b> Tus mensajes directos solo los ven tú y la otra persona; el equipo de Auri no los lee. Si reportas a alguien, el equipo ve lo que tú escribas y adjuntes en el reporte (por ejemplo, capturas o los mensajes que elijas enviar). En los chats de menores, la app bloquea automáticamente teléfonos, enlaces, redes sociales y fotos.</li>
<li><b>Comentarios.</b> Tus comentarios en un libro son visibles para quien pueda ver ese libro. Si la autoría desactiva los comentarios de su libro, se ocultan para el público pero no se borran: el equipo de moderación puede seguir viéndolos para atender reportes, y regresan si la autoría los vuelve a activar.</li>
<li><b>Almacenamiento en tu dispositivo.</b> Auri guarda en tu dispositivo datos de tu sesión, tus ajustes y tu progreso de lectura para funcionar. No usamos cookies de publicidad.</li>
<li><b>Cambios en esta política.</b> Si cambiamos esta política de forma importante, te avisaremos dentro de la app. Arriba figura la fecha de la última actualización.</li>
<li><b>Anuncios y seguimiento.</b> Auri no muestra anuncios ni te rastrea.</li>
<li><b>Tus derechos.</b> Puedes exportar tus datos, borrar los de este dispositivo o eliminar tu cuenta desde Ajustes, cuando quieras.</li>
<li><b>Otras funciones con IA.</b> Para funciones de IA distintas de la moderación (como el asistente para escribir) te avisaremos antes de enviar tus textos a un servicio externo y te pediremos permiso.</li>
<li><b>Auri y tus notas.</b> Cuando usas el asistente Auri en un libro tuyo (nunca en libros +18), se envía a Replicate, un servicio externo de IA, lo que le pides, el texto del capítulo que estás escribiendo y las notas privadas de ese libro, para que sus respuestas sean coherentes con tus personajes y tu mundo. Solo se usan tus propias notas, solo en ese momento, y nadie más puede verlas.</li>
<li><b>Novela visual.</b> Para crear la novela visual (fondos, escenas y sprites), el texto del capítulo, las descripciones de los personajes y lo que pides se envían a Replicate, que ejecuta modelos de IA de texto y de imágenes. Solo se envía lo necesario en ese momento.</li>
<li><b>Gasto de IA y lecturas pagadas.</b> Para controlar los costos de la novela visual y de Auri, la persona que administra la plataforma (Owner) puede ver cuántos capítulos pagó cada cuenta, cuántas gemas gastó y cuánto costó la IA usada por esa cuenta. No ve el contenido de tus conversaciones con Auri ni tus notas, solo esos totales de uso.</li>
<li><b>Revisión automática con IA.</b> Los capítulos que envías a revisión y las imágenes que subes (foto de perfil, banner y portadas) se envían a un servicio externo de moderación (OpenAI) solo para detectar contenido no permitido. Si una imagen se marca por error, puedes pedir que la revise una persona del equipo. No se usan para entrenar modelos ni para publicidad.</li>
<li><b>Pagos.</b> Las compras de AuriGems y AuriCoins las procesa PayPal. Auri nunca recibe ni guarda los datos de tu tarjeta ni de tu cuenta bancaria: se los das solo a PayPal, que los trata según su propia política de privacidad. De cada compra guardamos solo el identificador de la operación, tu cuenta de Auri, el paquete, el monto, el estado (pagado, reembolsado o en disputa), la fecha y el momento en que aceptaste los términos de compra. No guardamos tu correo, nombre ni dirección de PayPal. Si eliminas tu cuenta, estos registros se conservan sin ningún dato que te identifique, durante el tiempo que exijan las disputas y las obligaciones legales.</li>
<li><b>Eliminar tu cuenta.</b> Conservamos tus datos mientras tengas la cuenta. Al eliminarla borramos tu perfil, historias, biblioteca, personajes, comentarios y demás datos asociados a tu cuenta; pueden quedar copias de seguridad temporales. Los registros de pagos se conservan sin identificarte, como se explica arriba.</li>
<li><b>Música.</b> Las autoras pueden añadir a un capítulo un enlace de YouTube, de Spotify o un archivo .mp3. Cuando alguien reproduce la canción, su dispositivo se conecta a ese servicio (YouTube en modo de privacidad mejorada, Spotify o el sitio del archivo), que puede recibir su dirección IP y aplica su propia política de privacidad. Auri no usa tu cuenta de esas plataformas ni comparte tus datos con ellas.</li>
<li><b>Contacto.</b> Auri tiene su sede en Caracas, Venezuela. Para preguntas sobre tus datos, pedir acceso, corrección o eliminación, o hacer una queja, escribe a [correo de soporte]. Respondemos en un plazo de hasta 5 días hábiles.</li>
<li><b>Menores.</b> El contenido +18 es solo para personas adultas, y solo las personas mayores de 18 años pueden comprar; por ahora se basa en una declaración.</li></ol>
## @obs
- F (abogada): revisar la base legal para tratar datos en otros países; comparar con apps parecidas (inspirarse, no copiar).
## @changes_req
- Revisar base legal para datos fuera del país y confirmar si bastan las condiciones estándar de los proveedores.
## @gaps
- Falta nombrar a GitHub Pages y al servicio externo de portadas (postimg) en la política.
- Confirmar si el secreto GEMINI_API_KEY está activo; si lo está, nombrar a Google.
- Plazos de conservación ([30] y [60] días son propuesta).
- Procedimiento ante una filtración de datos.
- Verificar «no se usan para entrenar modelos» con cada proveedor antes de prometerlo.
- Cuando cambie, subir PRIVACY_DATE y TERMS_VERSION en la app.
## @log
- 2026-12-07 · Claude lo inventarió en Auri Desk a partir del documento de revisión («Auri: textos legales (borrador para revisión)») y de los textos que ya están en la app.
