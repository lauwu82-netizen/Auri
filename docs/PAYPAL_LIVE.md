# Pasar PayPal de pruebas (sandbox) a dinero real

Hacerlo solo cuando: (1) la revisión legal de los textos esté lista (docs/PENDIENTES_LEGALES.md), (2) hayas consultado a un contador, y (3) quieras abrir la tienda al público.

## Respuestas del asistente de PayPal (27 dic 2026, orientativas, no son una confirmación oficial)
- Monedas y gemas sin valor fuera de la app: en general no requieren aprobación previa.
- Productos digitales y suscripciones: admitidos; hay que describir bien lo que se recibe, guardar registros de entrega y dejar claros ciclos de cobro y cancelación.
- Chat entre usuarios: no requiere aprobación.
- Sorteos: prohibidos con comisión de entrada y premio salvo aprobación; evalúan si hay premio monetario. Sprites = cosmético sin valor en dinero (riesgo bajo, sin confirmar). Plan B: gemas moradas.
- Contenido +18 de la plataforma: sin respuesta directa; dicen que revisan el contenido de la plataforma. Pendiente de respuesta por escrito.
- Retiro desde Venezuela: pendiente de confirmar (ver Billetera › Retirar en la cuenta).

## Pasos
1. En developer.paypal.com cambia a **Live** (no Sandbox) y crea una app Live. Copia el **Client ID** y el **Secret** de Live.
2. En Supabase › Edge Functions › Secrets, cambia:
   - `PAYPAL_CLIENT_ID` → el Client ID de Live
   - `PAYPAL_CLIENT_SECRET` → el Secret de Live
   - `PAYPAL_ENV` → `live`
3. Crea un **webhook Live** en esa misma app Live, con la URL `https://gnhhxvqjtvchjmtizzua.supabase.co/functions/v1/pagos-aviso` y los mismos eventos (reembolsos, denegados, reversados y disputas). Guarda su ID en el secreto `PAYPAL_WEBHOOK_ID` (sustituye el de sandbox).
4. En `app.js` cambia `PAYPAL_CLIENT_ID` por el Client ID de Live y pon `PAYPAL_SANDBOX = false` (quita el aviso de modo de pruebas del panel de pagos). Sube el cambio a GitHub.
5. Los tres valores (Client ID, Secret y `PAYPAL_ENV`) deben ser del MISMO modo; si se mezclan sale el error `invalid_client`.
6. Prueba con una compra pequeña real con tu propia cuenta, y reembólsala para comprobar el webhook.
7. Abre la tienda al público: hoy solo la ven la Owner y las cuentas con `tester:store` (función `passOn()` en app.js y control en el servidor).

## Antes de abrir
- Límite mensual de compra para paquetes grandes (decidido, aún sin construir).
- Textos legales revisados y la traducción al inglés de los términos de compra.
- Nunca pongas el Secret de PayPal en el chat ni en GitHub: solo en los secretos de Supabase.
