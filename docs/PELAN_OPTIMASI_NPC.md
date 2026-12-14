# PELAN OPTIMASI KEPADATAN NPC (KIV — SELEPAS PETA 8x6 KM)

Matlamat: Tingkatkan jumlah trafik dan pejalan kaki supaya dunia 8x6 km terasa hidup tanpa menjatuhkan FPS di Android.

## 1. Trafik Kenderaan (Sasaran Kelihatan: 22 - 42 Buah Serentak)
- Kekalkan kolam model glTF penuh berdekatan (< 100 m): 10 / 14 / 18 buah ikut kualiti grafik.
- Lapisan Hantu Jarak Jauh (100 - 320 m): Lukis +12 / +18 / +24 siluet & lampu kereta menggunakan satu MultiMeshInstance3D tanpa fizik; tukar kepada model glTF kolam apabila masuk < 100 m.
- Fokus Spawn 80/20: Utamakan 75-80% spawn di hadapan arah pandu kamera dan recycle pantas trafik yang melepasi 60 m di belakang.
- AI Tick Staggering: Logik penuh & hitbox ketat hanya untuk trafik < 85 m; jarak 85-220 m dikira bergilir 10-15 Hz.

## 2. Pejalan Kaki (Sasaran: 30 / 50 / 75 Orang Di Kawasan Bandar & Resort)
- Satu pengurus pusat (PedestrianManager) menggunakan MultiMeshInstance3D untuk melukis badan/anggota secara pukal (minimum draw calls).
- Proximity Hitbox: Hanya semak perlanggaran untuk pejalan kaki dalam jarak < 25 m daripada pemain.
- NPC Storyline (informan/mekanik/boss) kekal nod individu berasingan (1-2 aktif pada satu masa).

## 3. Fail Wajib Diaudit Sebelum Bina Fasa NPC
- scripts/ai/TrafficAI.gd
- scripts/ai/PedestrianManager.gd
- scripts/ai/PedestrianAI.gd
