# Página de itch.io — Luz Agonizante

Todo lo que hay que pegar en itch (Dashboard → Create new project). Los archivos salen de `build/`
(no se suben al repo): `LuzAgonizante-web.zip` y `LuzAgonizante-windows.zip`.

## Datos del proyecto

| Campo | Valor |
|---|---|
| Title | Luz Agonizante |
| Project URL | `luz-agonizante` |
| Short description / tagline | La oscuridad te mata. La luz es tu única zona segura. |
| Classification | Games |
| Kind of project | HTML (se juega en el navegador) |
| Release status | Prototype (o "In development") |
| Pricing | No payments (gratis) |
| Genre | Action |
| Tags | metroidvania, roguelite, dark, action, platformer, godot, 3d, souls-like |
| Visibility | Primero **Draft**; pública cuando los dos lo hayan jugado en el navegador |

## Uploads

1. `LuzAgonizante-web.zip` → marcar **"This file will be played in the browser"**.
2. `LuzAgonizante-windows.zip` → marcar **Windows**.

**Embed options:** tamaño del visor **1280 × 720**, activar **Fullscreen button** y **Click to launch in fullscreen**
desactivado. "SharedArrayBuffer support": **no** hace falta (se exportó sin hilos).

## Descripción (pegar en "Description")

> **Luz Agonizante** es un plataformas de acción 2.5D en unas ruinas que se tragó la sombra.
> Eres **Ceniza**, la última que todavía lleva una llama. En la oscuridad pierdes vida cada segundo;
> junto a las antorchas estás a salvo y te curas. Cada salto entre dos luces es una apuesta.
>
> **Cómo se juega**
> - Explora cuatro etapas: Las Tumbas, Las Catacumbas, La Guardia y el Trono de la Sombra.
> - Cada etapa está cerrada por un **Sello de luz**: cumple su objetivo (vencer a un guardián, tomar una llave,
>   derrotar enemigos) para romperlo.
> - Pelea contra esqueletos que corren (Carroñeros), colosos que aplastan, escupidores de veneno y espectros que
>   caen en picada desde el aire.
> - Golpear carga el **Estallido de luz**: una onda que daña, rompe proyectiles y te protege un instante.
> - Al final te espera la **Sombra Madre**.
> - Si mueres, empiezas de nuevo desde las Tumbas.
>
> **Controles**
>
> | Tecla | Acción |
> |---|---|
> | A / D o flechas | Moverse |
> | Espacio | Saltar (doble salto en el aire) |
> | S + Espacio | Bajar de una plataforma |
> | J | Atacar (combo de 3 golpes) |
> | Shift | Esquivar |
> | K | Estallido de luz (cuando está cargado) |
> | M | Mapa |
> | Esc | Pausa |
>
> **Consejo:** mira el color de la barra de vida. Dorada = a salvo, gris = penumbra (-2/s), morada = oscuridad (-8/s).

## Créditos (pegar al final de la descripción)

> Hecho por **Julián Corredor** y **Diomar Arias** — Uniempresarial, Programación de Videojuegos 2.
>
> - Motor: Godot 4.7 (render Compatibility).
> - Ceniza: KayKit Character Pack: Adventurers, de Kay Lousberg (CC0).
> - Esqueletos, ruinas y accesorios: pack de ruinas "Skely" [autor y licencia: completar].
> - Muros y utilería: "FreeSample" [autor y licencia: completar].
> - Personajes de prueba: Kenney Mini Characters (CC0).

## Imágenes

| Qué | Tamaño | De dónde |
|---|---|---|
| Portada (Cover image) | 630 × 500 | recortar `portada.png` del pitch (Ceniza junto a la antorcha, sin HUD) |
| Capturas (Screenshots) | 1920 × 1080 | 4 o 5: luz, oscuridad, Escupidor, Espectro, mapa (las mismas del pitch deck) |
| GIF de combate | ~800 px de ancho, < 3 MB | grabar 5 s peleando con un Carroñero (ShareX o ScreenToGif) |

## Antes de publicar

- [ ] Abrir la página en Chrome y en otro navegador: carga, se mueve, el mapa abre con `M`, Esc pausa.
- [ ] Pantalla completa funciona.
- [ ] Nada se ve negro del todo (en web a veces se ve más oscuro).
- [ ] Agregar al compañero en **Edit → Admins** como colaborador.
- [ ] Pasar de Draft a **Public** y poner el enlace en la última diapositiva del pitch deck.
