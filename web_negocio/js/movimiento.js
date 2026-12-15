/* Movimiento (GSAP + Lenis). Sin ellos, o con "reducir movimiento", la página se ve completa y quieta. */
(() => {
  const barra = document.querySelector('.barra');
  const marcar = () => barra.classList.toggle('is-solida', scrollY > 24);
  marcar();
  addEventListener('scroll', marcar, { passive: true });

  const quieto = matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (quieto || !window.gsap || !window.ScrollTrigger) return;

  gsap.registerPlugin(ScrollTrigger);

  if (window.Lenis) {
    const lenis = new Lenis({ anchors: { offset: -64 } });
    lenis.on('scroll', ScrollTrigger.update);
    gsap.ticker.add(t => lenis.raf(t * 1000));
    gsap.ticker.lagSmoothing(0);
  }

  // Portada: el nombre baja más lento, la foto se acerca y el sello se va.
  const salida = { trigger: '.hero', start: 'top top', end: 'bottom top', scrub: true };
  gsap.to('.hero__marca', { yPercent: 45, ease: 'none', scrollTrigger: salida });
  gsap.to('.hero__foto', { scale: 1.1, ease: 'none', scrollTrigger: salida });
  gsap.to('.sello', { yPercent: -120, rotation: 25, ease: 'none', scrollTrigger: salida });

  // Entrada de las letras del nombre
  gsap.from('.hero__marca span', { yPercent: 40, opacity: 0, duration: 0.9, stagger: 0.08, ease: 'power3.out' });

  // Cinta: avanza con el scroll
  gsap.to('.cinta__pista', {
    xPercent: -25, ease: 'none',
    scrollTrigger: { trigger: '.cinta', start: 'top bottom', end: 'bottom top', scrub: true }
  });

  // Paneles de la app: el anterior se encoge un poco cuando llega el siguiente
  const paneles = gsap.utils.toArray('.apanel');
  paneles.forEach((panel, i) => {
    const siguiente = paneles[i + 1];
    if (siguiente) {
      gsap.to(panel, {
        scale: 0.94, ease: 'none',
        scrollTrigger: { trigger: siguiente, start: 'top 75%', end: 'top 72px', scrub: true }
      });
    }
    gsap.from(panel.querySelector('.apanel__grito'), {
      yPercent: -30, ease: 'none',
      scrollTrigger: { trigger: panel, start: 'top bottom', end: 'top 30%', scrub: true }
    });
    gsap.from(panel.querySelectorAll('.tel, .hoja'), {
      y: 80, opacity: 0, duration: 0.8, stagger: 0.12, ease: 'power3.out',
      scrollTrigger: { trigger: panel, start: 'top 70%' }
    });
  });

  // Aparición de títulos, tarjetas y fotos
  ScrollTrigger.batch('.rev', {
    start: 'top 90%', once: true,
    onEnter: els => gsap.from(els, { y: 48, opacity: 0, duration: 0.8, stagger: 0.1, ease: 'power3.out', clearProps: 'transform,opacity' })
  });

  // Pasos: la línea de pespunte aparece de izquierda a derecha
  gsap.from('.paso', { y: 60, opacity: 0, duration: 0.8, stagger: 0.15, scrollTrigger: { trigger: '.pasos', start: 'top 80%' } });

  addEventListener('load', () => ScrollTrigger.refresh());
})();
