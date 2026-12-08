---
slug: pendientes-legales
title: Lista de pendientes legales (lista de trabajo)
cat: Apoyo
grp: apoyo
status: borrador
version: v1 · 2026-12-07
order: 28
jur: Latinoamérica
jur_pending: 
sent_at: 
reviewer: 
approved_at: 
approved_by: 
---
## @summary
Todos los puntos legales abiertos o resueltos (borrador), con las decisiones de Daniela y los comentarios de la abogada.
## @body
# Pendientes legales de Auri

Estado: borradores hechos por Claude; ninguno es asesoría legal. Todo se revisa con un abogado/a (textos) y un contador/a (impuestos) antes de abrir pagos reales al público.

## Hecho
- Pestaña «💳 Pagos» (solo Owner) en Moderación para ver movimientos sin entrar a Supabase.
- Contacto del vendedor (sede Caracas, Venezuela; correo de soporte; 5 días hábiles) en términos de compra, privacidad y Acerca de.
- Precios en USD con impuestos incluidos y nota sobre comisiones/conversión de PayPal (términos de compra).

## Prioridad alta, antes de cobrar dinero real
1. Identidad del vendedor: confirmar si basta «Auri, Caracas, Venezuela» o hace falta nombre legal/dirección.
2. Impuestos (IVA/ventas digitales por país del comprador; Venezuela): consultar a un contador. Vende a cualquier país.
3. HECHO (borrador): cláusula de entrega inmediata y «sin perjuicio de tus derechos legales» en términos de compra, y aviso en la casilla de compra. Revisar con abogado si basta una casilla o hacen falta dos.
4. HECHO (borrador): el saldo no caduca; prohibido venderlo o transferirlo fuera de la app (puede causar suspensión); si Auri cierra, aviso de al menos 30 días con plazo para usarlo. El abogado/a confirma el plazo y la redacción.
5. DECIDIDO: se deja el azar con probabilidades visibles. Plan B si un país o el profesional legal lo restringe: el sorteo de sprites pasa a gemas moradas (gratis o por anuncios), no a monedas ni gemas cian. Confirmar por país y que las gemas moradas no cuenten como pago.
6. HECHO (borrador): términos generales de uso (aceptación y cambios, edad, una cuenta por persona con excepciones, cuenta, uso permitido, suspensión, servicio «tal cual», límite de responsabilidad, ley de Venezuela y tribunales de Caracas, idioma). El abogado/a confirma la ley aplicable y la redacción.
7. HECHO (borrador): licencia gratuita y no exclusiva solo para operar Auri; termina al borrar la obra o la cuenta (quedan copias de seguridad temporales); Auri no vende las obras ni las usa para entrenar IA. Confirmar con el abogado/a, y verificar que lo de «no entrenar IA» sea cierto también con los proveedores externos.
8. HECHO (borrador): reclamo por correo con obra, enlace, prueba y contacto; revisión humana en hasta 5 días hábiles; la obra se oculta mientras se aclara; se avisa a quien publicó y puede responder; reincidencia puede causar pérdida de la cuenta (sin número fijo). El abogado/a confirma si hace falta un formato tipo DMCA y qué agente designar.

## Privacidad
9. HECHO (borrador): privacidad dice que Supabase está en EE. UU. y que PayPal, OpenAI y Replicate pueden tratar datos en otros países. Confirmar con el abogado/a si hace falta base legal o cláusulas adicionales.
10. HECHO (borrador): contacto y plazo de 5 días hábiles para solicitudes; al eliminar la cuenta se borra todo lo asociado y los pagos se conservan sin identificar (SQL 99). Confirmar con el abogado/a los tiempos de conservación y copias de seguridad.
11. HECHO (borrador): los mensajes directos solo los ven las dos personas; el equipo no los lee; en un reporte ve solo lo que la persona escriba y adjunte. Quien reporta puede adjuntar al reporte los mensajes que elija (hecho); el equipo no puede leer conversaciones no reportadas. Revisar con el abogado/a si esto basta para la seguridad de menores.
12. HECHO (borrador): privacidad nombra a Replicate para Auri (asistente) y la novela visual. PENDIENTE: confirmar si el secreto GEMINI_API_KEY (segunda revisión con Google Gemini) está activo en Supabase; si lo está, nombrar a Google en la privacidad.
13. HECHO (borrador): privacidad explica el almacenamiento local y que no hay cookies de publicidad, y muestra la fecha de última actualización (2026-11-29).
14. HECHO (borrador): aviso dentro de la app ante cambios importantes. Falta decidir con el abogado/a si hace falta pedir aceptación nueva.

## Menores y edad
15. HECHO (borrador): edad mínima 13 años; los términos dicen que quien sea menor según la ley de su país necesita permiso de madre, padre o tutor; compras con dinero real solo mayores de 18. El abogado/a decide si hace falta subir a 16 en algunos países o verificar el permiso (p. ej. correo del tutor).
16. La edad es solo una declaración; valorar algo más fuerte para compras.

20. HECHO (borrador): música en capítulos (embeds de YouTube en modo privacidad mejorada y Spotify, o .mp3 externo): aviso en privacidad y regla en términos de contenido. Riesgo a revisar: enlaces .mp3 de fuentes ilegales; valorar permitir solo YouTube y Spotify.

## Otros
17. HECHO (borrador): prevalece el español en los términos generales.
18. HECHO: al registrarse se guarda la versión de los términos aceptada (columna terms_version, SQL 100; vacío = cuenta anterior). Cuando cambien los términos, subir TERMS_VERSION en app.js y la fecha de privacidad (PRIVACY_DATE).
19. HECHO: cuenta de prueba RiRi y su contraseña quitadas del código (las cuentas reales en Supabase se borran con SQL).

## Nuevo proveedor de IA (Venice.ai) — PENDIENTE, aún no integrado
21. Se planea sumar Venice.ai como proveedor de IA para analizar novelas visuales +18 y ayudar a escribir libros con temas maduros, sin riesgo de perder la cuenta del proveedor actual (Replicate). Antes de activarlo:
   - Actualizar la política de privacidad (nuevo proveedor que recibe texto/imágenes, en qué países, qué se envía) y los términos (uso de IA para contenido +18).
   - Solo para libros marcados +18 y cuentas de personas mayores de edad; nunca con menores en el contenido ni en la cuenta (revisar si la verificación de edad por declaración alcanza para esto, ver punto 16).
   - Revisar las reglas de uso del proveedor (contenido permitido y prohibido) para que Auri no las incumpla.
   - Decidir con el abogado/a la redacción y los límites (por ejemplo, +18 «soft»: nada explícito).
   - Guardar la clave del proveedor solo como secreto de las Edge Functions de Supabase, nunca en el código ni en GitHub.

## Comentarios de la abogada (3 dic 2026) — se trabajan por partes
Prioridad alta antes de cobrar dinero real: menores y compras. (Lo de investigar la ley venezolana de compras electrónicas ya lo hizo Daniela.)
A. Identidad del vendedor (PayPal): ¿basta «Auri, Caracas, Venezuela» o hace falta nombre legal y dirección? ¿Hace falta constituir una empresa? (la dirección personal no debe salir en textos públicos)
B. Impuestos/IVA digital por país del comprador: consultar a un contador (ya anotado en el punto 2).
C. Redactar la cláusula de entrega inmediata «sin perjuicio de los derechos legales» en términos de compra, para que ella la revise.
D. Saldo (monedas/gemas): no caduca; prohibido venderlo o transferirlo fuera de la app, lo cual puede causar suspensión. Redactarlo.
E. Reglas y faltas que pueden causar suspensión de la cuenta (con un buen procedimiento, de acuerdo con la normativa actual): listar las faltas posibles en Auri.
F. Privacidad: proveedores (Supabase en Estados Unidos, OpenAI, Replicate…): tratamiento de datos en otros países; confirmar con abogado base legal o cláusulas adicionales. Comparar con políticas de apps parecidas (inspirarse, no copiar).
G. Menores (lo más delicado): clasificar el contenido por público al que va dirigido; hay que leer/filtrar libros; sección de menores muy clara y didáctica.
H. Punto 6 (cambios de términos): confirmar con abogado; pedir nueva aceptación en todo cambio importante.
I. Compras de menores: la edad es solo declaración; para pagos con tarjeta/PayPal verificar datos de la persona (verificación de edad/identidad) según el contenido a comprar; contenido explícito solo para mayores; posible foto del documento (ID) para comprar.
J. Documentos legales a preparar para su revisión: términos y condiciones generales, política de privacidad, términos de compra y pagos, términos de suscripciones (VIP), política de monedas. Prioridad: términos de compra y pagos (comparar con apps similares, sin copiar).

## Colaboraciones mensuales con novelas visuales (pendiente, prioridad)
Daniela quiere hacer colaboraciones mensuales con novelas visuales. Aprovechar a la abogada para los términos de colaboración (derechos de autor y licencia de la obra, pagos o reparto, plazos y exclusividad, créditos, uso de imágenes y personajes, contenido +18 y menores, cómo se termina la colaboración). Se arma después de los términos de compra y de menores.

## @gaps
- Es una lista de trabajo; también vive en docs/PENDIENTES_LEGALES.md del repositorio.
## @log
- 2026-12-07 · Claude lo inventarió en Auri Desk a partir del documento de revisión («Auri: textos legales (borrador para revisión)») y de los textos que ya están en la app.
