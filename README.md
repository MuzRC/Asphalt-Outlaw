# Asphalt Outlaw

**Asphalt Outlaw** is a lightweight, high-performance 3D open-world driving game designed specifically for Android devices. Inspired by classic street-racing and free-roam sandbox titles, it focuses on responsive vehicle physics, seamless exploration, and intense police chases without heavy hardware overhead.

---

## Key Features

### Open-World Exploration
* **Seamless Loop Map:** Drive freely across four distinct zones—an urban downtown core, a high-speed coastal highway, a technical mountain pass (*touge*), and an industrial stunt dockyard.
* **Mobile-First Optimization:** Built with modular road geometry, distance fog, and Level of Detail (LOD) culling to maintain a smooth, stable framerate on budget and mid-range Android devices.

### Responsive Driving Physics
* **Raycast Vehicle Simulation:** Balanced spring-damper suspension, dynamic downforce, and tuned lateral tire grip for satisfying cornering and controlled drifting.
* **Dual Transmission Modes:** Switch seamlessly between **Automatic** (with kickdown logic) and **Manual** (`+`/`-` gear shifting with rev limiter).
* **Adaptive Touch Controls:** Speed-sensitive steering, smoothing, and subtle counter-steer assist tailored for thumb controls (Buttons, Virtual Wheel, or Gyroscope).

### Dynamic Traffic & Police Pursuits
* **Hybrid Traffic System:** Lightweight waypoint-based civilian traffic with object pooling that keeps streets alive without draining CPU/RAM.
* **3-Star Wanted System:** Trigger police chases through reckless driving or collisions. Evade patrol cars using line-of-sight mechanics, alleyways, and cooldown zones—or break through 3-star roadblocks.

### Garage, Customization & Progression
* **Diverse Car Roster:** Unlock and drive distinct vehicle archetypes, from agile daily commuters and classic manual drift coupes to heavy 4x4 pickups and high-speed supercars.
* **Visual & Performance Tuning:** Customize paint finishes (Gloss, Metallic, Matte), rims, ride height, window tint, and stage-based upgrades for Engine/Turbo, Tires, Brakes, and Transmission.
* **Free-Roam Activities:** Earn cash through express/fragile courier deliveries, point-to-point street sprints, drift zones, speed traps, and hidden collectibles.

---

## Tech Stack & Target Platform
* **Engine:** Godot Engine 4 (GDScript)
* **Target Platform:** Android (APK)
* **Architecture:** Offline-first with lightweight local JSON save progression.

---

## Author
Created by **Musa Bin Sarudin**
