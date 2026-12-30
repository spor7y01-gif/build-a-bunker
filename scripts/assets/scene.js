// Draws a dumped model with three.js, using the same shapes and axes as Roblox primitives.
import * as THREE from "three";

const cylinder = new THREE.CylinderGeometry(0.5, 0.5, 1, 24).rotateZ(Math.PI / 2); // Along X.
const ball = new THREE.SphereGeometry(0.5, 20, 14);
const block = new THREE.BoxGeometry(1, 1, 1);
// Full height at +Z, sloping down to the front edge at -Z.
const wedge = new THREE.ExtrudeGeometry(
	new THREE.Shape([new THREE.Vector2(-0.5, -0.5), new THREE.Vector2(0.5, -0.5), new THREE.Vector2(0.5, 0.5)]),
	{ depth: 1, bevelEnabled: false },
)
	.translate(0, 0, -0.5)
	.rotateY(-Math.PI / 2);
const geometries = { Block: block, Cylinder: cylinder, Ball: ball, WedgePart: wedge };

export function buildModel(model) {
	const root = new THREE.Group();
	const groups = {};
	for (const part of model.parts) {
		const neon = part.material === "Neon";
		const material = new THREE.MeshStandardMaterial({
			color: neon ? 0x000000 : part.color,
			emissive: neon ? part.color : 0x000000,
			emissiveIntensity: 1,
			roughness: part.material === "Metal" ? 0.45 : 0.85,
			metalness: part.material === "Metal" ? 0.35 : 0,
			transparent: part.transparency > 0,
			opacity: 1 - part.transparency,
		});
		const mesh = new THREE.Mesh(geometries[part.shape], material);
		const [x, y, z, a, b, c, d, e, f, g, h, i] = part.cframe;
		const matrix = new THREE.Matrix4().set(a, b, c, x, d, e, f, y, g, h, i, z, 0, 0, 0, 1);
		matrix.scale(new THREE.Vector3(...part.size));
		let parent = root;
		if (part.group) {
			if (!groups[part.group]) {
				// The first part of a moving group sits on its pivot.
				const pivot = new THREE.Group();
				pivot.position.set(x, y, z);
				pivot.userData.motion = model.motions[part.group];
				groups[part.group] = pivot;
				root.add(pivot);
			}
			parent = groups[part.group];
			const p = parent.position;
			matrix.premultiply(new THREE.Matrix4().makeTranslation(-p.x, -p.y, -p.z));
		}
		matrix.decompose(mesh.position, mesh.quaternion, mesh.scale);
		mesh.castShadow = mesh.receiveShadow = !neon && part.transparency === 0;
		parent.add(mesh);
	}
	root.userData.groups = Object.values(groups);
	return root;
}

export function buildScene(model) {
	const scene = new THREE.Scene();
	const root = buildModel(model);
	scene.add(root);
	root.updateMatrixWorld(true);
	const box = new THREE.Box3().setFromObject(root);
	const center = box.getCenter(new THREE.Vector3());
	const radius = box.getSize(new THREE.Vector3()).length() / 2;
	scene.add(new THREE.HemisphereLight(0xeaf4ff, 0x59636f, 1.9));
	const sun = new THREE.DirectionalLight(0xfff1dc, 2.4);
	sun.position.copy(center).add(new THREE.Vector3(-1, 2, -1.6).multiplyScalar(radius * 1.5));
	sun.target.position.copy(center);
	sun.castShadow = true;
	sun.shadow.mapSize.set(1024, 1024);
	Object.assign(sun.shadow.camera, { left: -radius, right: radius, top: radius, bottom: -radius });
	Object.assign(sun.shadow.camera, { near: 0.1, far: radius * 8 });
	sun.shadow.normalBias = 0.03;
	scene.add(sun, sun.target);
	return { scene, root, center, radius };
}

export function placeCamera(camera, view, yaw = 0.6, pitch = 0.42) {
	const distance = (view.radius / Math.sin((camera.fov * Math.PI) / 360)) * 1.02;
	// Yaw 0 looks at the front of the model, which faces -Z.
	const flat = Math.cos(pitch) * distance;
	camera.position.set(Math.sin(yaw) * flat, Math.sin(pitch) * distance, -Math.cos(yaw) * flat);
	camera.position.add(view.center);
	camera.lookAt(view.center);
}

let renderer;
export function getRenderer() {
	if (!renderer) {
		renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
		renderer.shadowMap.enabled = true;
		renderer.shadowMap.type = THREE.PCFSoftShadowMap;
	}
	return renderer;
}

export function renderStill(model, width, height) {
	const view = buildScene(model);
	const camera = new THREE.PerspectiveCamera(30, width / height, 0.1, 500);
	placeCamera(camera, view);
	getRenderer().setSize(width, height, false);
	getRenderer().render(view.scene, camera);
	return getRenderer().domElement.toDataURL("image/png");
}
