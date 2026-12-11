// Tokenización de pagos en el navegador (Mercado Pago o Culqi).
// Los datos de tarjeta/Yape van directo a la pasarela; a nuestro servidor solo llega el token.
// Lo usa la app Flutter web (window.abbaTokenizar) y la página pagar.html dentro de la app móvil.
(function () {
  const cargados = {};
  function cargarScript(src) {
    if (cargados[src]) return cargados[src];
    cargados[src] = new Promise((ok, mal) => {
      const s = document.createElement("script");
      s.src = src;
      s.onload = ok;
      s.onerror = () => mal(new Error("No se pudo cargar la pasarela de pago"));
      document.head.appendChild(s);
    });
    return cargados[src];
  }

  function modal() {
    const fondo = document.createElement("div");
    fondo.style.cssText =
      "position:fixed;inset:0;background:rgba(21,19,14,.55);z-index:99999;display:flex;align-items:flex-end;justify-content:center";
    const caja = document.createElement("div");
    caja.style.cssText =
      "background:#FCFAF3;width:100%;max-width:480px;max-height:92vh;overflow:auto;border-radius:24px 24px 0 0;padding:16px";
    const cerrar = document.createElement("button");
    cerrar.textContent = "Cancelar";
    cerrar.style.cssText =
      "border:0;background:none;color:#434C1B;font:600 15px system-ui;padding:8px;margin-bottom:4px";
    const cont = document.createElement("div");
    cont.id = "abba-brick-" + Date.now();
    caja.append(cerrar, cont);
    fondo.appendChild(caja);
    document.body.appendChild(fondo);
    return { fondo, cerrar, cont, quitar: () => fondo.remove() };
  }

  // ---------- Mercado Pago ----------
  async function mercadoPago(o) {
    await cargarScript("https://sdk.mercadopago.com/js/v2");
    const mp = new window.MercadoPago(o.publicKey, { locale: "es-PE" });

    if (o.metodo === "yape") {
      // Yape: celular + código de aprobación (OTP) que el cliente ve en su app Yape.
      const yape = mp.yape({ otp: o.otp, phoneNumber: o.celular });
      const t = await yape.create();
      return { token: t.id, metodo_pago_id: "yape" };
    }

    // Tarjeta: Card Payment Brick en un modal.
    const m = modal();
    return new Promise((ok, mal) => {
      m.cerrar.onclick = () => { m.quitar(); mal(new Error("cancelado")); };
      mp.bricks().create("cardPayment", m.cont.id, {
        initialization: { amount: o.montoCent / 100, payer: { email: o.email || "" } },
        customization: { paymentMethods: { maxInstallments: 1 }, visual: { style: { theme: "default" } } },
        callbacks: {
          onReady: () => {},
          onError: (e) => console.warn("Brick:", e),
          onSubmit: (datos) => {
            m.quitar();
            ok({ token: datos.token, metodo_pago_id: datos.payment_method_id });
            return Promise.resolve();
          },
        },
      }).catch((e) => { m.quitar(); mal(e); });
    });
  }

  // ---------- Culqi ----------
  async function culqi(o) {
    await cargarScript("https://checkout.culqi.com/js/v4");
    const C = window.Culqi;
    C.publicKey = o.publicKey;
    C.settings({ title: "Abba", currency: "PEN", amount: o.montoCent });
    C.options({
      lang: "es",
      paymentMethods: { tarjeta: o.metodo === "tarjeta", yape: o.metodo === "yape" },
      style: { bannerColor: "#434C1B", buttonBackground: "#434C1B", priceColor: "#434C1B" },
    });
    return new Promise((ok, mal) => {
      window.culqi = function () {
        if (C.token) {
          C.close();
          ok({ token: C.token.id, metodo_pago_id: o.metodo });
        } else if (C.error) {
          mal(new Error(C.error.user_message || "Pago rechazado"));
        }
      };
      C.open();
    });
  }

  /**
   * o = { pasarela: "mercadopago"|"culqi", publicKey, metodo: "yape"|"tarjeta",
   *       montoCent, email?, celular?, otp? }
   * → Promise<{ token, metodo_pago_id }>
   */
  window.abbaTokenizar = function (o) {
    if (typeof o === "string") o = JSON.parse(o);
    return o.pasarela === "culqi" ? culqi(o) : mercadoPago(o);
  };
})();
