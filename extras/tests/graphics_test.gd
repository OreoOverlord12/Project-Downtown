extends SceneTree
## Which graphics cards go straight to OpenGL, and is the list of certificates readable?
## godot --headless --path . --script extras/tests/graphics_test.gd
const OLD := ["NVIDIA GeForce GTX 770M|1.0", "NVIDIA GeForce GTX 770M|1.1", "GeForce GTX 660|1.2", "NVIDIA GeForce GTX 780 Ti|1.2", "NVIDIA GeForce GT 710|1.2", "NVIDIA GeForce GT 740M|1.1", "GeForce 710M|1.1", "NVIDIA GeForce GTX TITAN Black|1.2", "NVIDIA GeForce GTX TITAN|1.2", "NVIDIA GeForce GTX 880M|1.1", "NVIDIA GeForce 920M|1.1", "NVIDIA Quadro K2000|1.2", "Quadro K1100M|1.1", "NVIDIA GeForce GTX 770 (NVK NVE4)|1.2", "Intel(R) HD Graphics 4600 (HSW GT2)|1.2", "Intel(R) HD Graphics 4000 (IVB GT2)|1.2", "Intel(R) HD Graphics 4400|1.1", "Intel(R) Iris(TM) Pro Graphics 5200|1.1", "NVIDIA GeForce GTX 1060 6GB|1.0", "AMD Radeon R9 200 Series|1.0"]
const FINE := ["NVIDIA GeForce GTX 750 Ti|1.3", "NVIDIA GeForce GTX 745|1.3", "NVIDIA GeForce 840M|1.3", "NVIDIA GeForce GTX 850M|1.3", "NVIDIA GeForce GTX 960M|1.3", "NVIDIA GeForce GTX 970|1.3", "NVIDIA GeForce GTX TITAN X|1.3", "NVIDIA GeForce GTX 1050|1.3", "NVIDIA GeForce GTX 1650|1.4", "NVIDIA GeForce GT 1030|1.4", "NVIDIA GeForce MX450|1.4", "NVIDIA GeForce RTX 2070|1.4", "NVIDIA GeForce RTX 4080 SUPER|1.4", "NVIDIA GeForce RTX 4070|1.4", "NVIDIA GeForce RTX 5070 Ti|1.4", "NVIDIA GeForce RTX 5060 Laptop GPU|1.4", "NVIDIA Quadro K620|1.3", "NVIDIA Quadro K2200|1.3", "NVIDIA RTX 500 Ada Generation Laptop GPU|1.4", "Quadro RTX 4000|1.4", "AMD Radeon RX 6950 XT|1.4", "AMD Radeon RX 6950 XT (RADV NAVI21)|1.4", "AMD Ryzen Z2 Extreme (RADV STRIX1)|1.4", "AMD Radeon RX 580 Series|1.3", "AMD Radeon HD 7700 Series|1.2", "AMD Radeon(TM) 780M|1.4", "AMD Radeon 760M Graphics|1.4", "AMD Radeon(TM) 740M|1.4", "Intel(R) UHD Graphics 620|1.3", "Intel(R) HD Graphics 530|1.3", "Intel(R) HD Graphics 5500|1.3", "Intel(R) Iris(R) Xe Graphics|1.4", "Intel(R) Arc(TM) A750 Graphics|1.4", "Intel(R) Arc(TM) B580 Graphics|1.4", "Intel(R) UHD Graphics 770|1.4", "llvmpipe (LLVM 20.1.2, 256 bits)|1.4", "NVIDIA GeForce RTX 3060|0"]
func _initialize() -> void:
	var g: GDScript = load("res://scripts/client/graphics.gd")
	var bad := 0
	for l: Array in [[OLD, true], [FINE, false]]:
		for c: String in l[0]:
			var got: bool = g.is_old(c.get_slice("|", 0), float(c.get_slice("|", 1)))
			if got != l[1]:
				bad += 1
				print("WRONG: ", c, " -> ", got)
	var cert := load("res://scripts/update/roots.crt") as X509Certificate
	var text := cert.save_to_string() if cert != null else ""
	print("certificates: ", text.count("BEGIN CERTIFICATE"))
	if text.count("BEGIN CERTIFICATE") < 80:
		bad += 1
	print("ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	quit(1 if bad > 0 else 0)
