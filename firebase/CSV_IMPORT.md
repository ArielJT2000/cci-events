# Importación CSV / Excel diaria

Sube cada día el export completo del formulario (**CSV** o **Excel .xlsx**). Sirve el export de Fluent Forms / WordPress (columnas en español/inglés). La app:

- **Crea** pase + envía correo/QR solo a filas **nuevas** (celular o correo que aún no existen en el evento).
- **Actualiza** refrigerio/almuerzo, camisa, talla, ministerio, notas y método de pago de las ya registradas.
- **No** reenvía correo ni regenera el token/QR de existentes.
- **Efectivo:** se crea el pase pero **no** se envía correo. Confirma el cobro y envía la invitación a mano desde Personas → pase → Enviar por correo.

## Si alguien llena el formulario 2 veces

| Caso | Qué pasa |
|------|----------|
| Mismo celular **o** mismo correo | Un solo pase. Al reimportar gana la **última** fila (datos más recientes). No se crea otro QR ni se reenvía correo. |
| Celular y correo distintos | Se tratan como dos personas → dos pases. |

Dentro del mismo CSV, si hay dos filas de la misma persona, también gana la última.

## Columnas (Fluent Forms / export real)

| Encabezado típico | Uso |
|-------------------|-----|
| `Name` / `nombre` | Nombre |
| `Correo electrónico` / `correo` | Email |
| `Número telefónico` / `celular` | Teléfono (`+504…` o 8 dígitos) |
| `¿Desea incluir almuerzo?` / `refrigerio` | Refrigerio sí/no |
| `Método de pago` | Transferencia / Efectivo |
| `Inscripción` | Rol (Staff / Participante) → ministerio |
| `Celebración a la que asiste` | Se guarda en notas |

También: `camisa`, `talla`, `ministerio`, `notas`. Separador CSV: `,` o `;`. Archivos: `.csv`, `.txt`, `.xlsx`.

## Ejemplo Fluent Forms

```csv
Name,"Correo electrónico","Número telefónico",Inscripción,"¿Desea incluir almuerzo? (Opcional)","Método de pago"
"Ana López",ana@correo.com,'+50494757562,Participante,Si,Transferencia
"Luis Pérez",luis@correo.com,'+50499887766,Staff,,Efectivo
```

Luis (Efectivo) queda registrado sin correo automático.

## Cómo exportar

1. Desde Fluent Forms / hoja: descargar **CSV** o **Excel**.
2. En la app: Importar lista → **Elegir CSV o Excel**.
3. Dejar activo “Enviar correo solo a nuevas”.

Al día siguiente vuelve a subir el **mismo export completo**: quienes ya estaban solo se actualizan; los nuevos (no efectivo) reciben el pase.

Ver también `EMAIL_WALLET.md` para el envío por Resend.
