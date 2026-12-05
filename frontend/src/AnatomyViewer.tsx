import { Component, Suspense, useRef, useState, type ComponentRef, type ReactNode } from 'react';
import { Canvas, useThree } from '@react-three/fiber';
import { useGLTF, Html, Stage, OrbitControls } from '@react-three/drei';
import { RotateCw } from 'lucide-react';
import type { OrganId } from './BodyMap';

const ORGAN_COORDS: Record<OrganId, [number, number, number][]> = {
  brain: [[0, 1.87, 0.04]],
  eyes: [[-0.034, 1.82, 0.10], [0.034, 1.82, 0.10]],
  lungs: [[-0.12, 1.46, 0.12], [0.12, 1.46, 0.12]],
  heart: [[0.04, 1.41, 0.15]],
  liver: [[-0.10, 1.30, 0.13]],
  stomach: [[0.10, 1.26, 0.12]],
  kidneys: [[-0.115, 1.20, -0.08], [0.115, 1.20, -0.08]],
  intestines: [[0, 1.12, 0.12]],
  bladder: [[0, 0.99, 0.10]],
  thyroid: [[0, 1.64, 0.06]],
  spleen: [[0.14, 1.28, 0.03]],
  pancreas: [[0, 1.23, 0.10]],
  bones: [], blood: []
};

function GlowOrb({ position }: { position: [number, number, number] }) {
  return (
    <mesh position={position}>
      <sphereGeometry args={[0.038, 20, 20]} />
      <meshStandardMaterial color="#a84231" emissive="#a84231" emissiveIntensity={0.5} />
    </mesh>
  );
}

function AnatomyModel({ affectedOrgans }: { affectedOrgans: OrganId[] }) {
  const { scene } = useGLTF('/front_body_anatomy.glb');

  return (
    <group>
      <primitive object={scene} />
      {affectedOrgans.map(organ =>
        (ORGAN_COORDS[organ] || []).map((pos, idx) => (
          <GlowOrb key={`${organ}-${idx}`} position={pos} />
        ))
      )}
    </group>
  );
}


function AnatomyFallback() {
  return <img src="/realistic_body_map.png" alt="Human anatomy reference" />;
}

class ViewerBoundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  state = { failed: false };

  static getDerivedStateFromError() {
    return { failed: true };
  }

  render() {
    return this.state.failed ? <AnatomyFallback /> : this.props.children;
  }
}

function ModelControls({
  controls,
  rotating,
}: {
  controls: React.RefObject<ComponentRef<typeof OrbitControls> | null>;
  rotating: boolean;
}) {
  const invalidate = useThree(state => state.invalidate);
  return <OrbitControls ref={controls} onChange={() => invalidate()} enableZoom={false} autoRotate={rotating} autoRotateSpeed={1} />;
}

export default function AnatomyViewer({ title, affectedOrgans }: { title: string; affectedOrgans: OrganId[] }) {
  const controls = useRef<ComponentRef<typeof OrbitControls>>(null);
  const [rotating, setRotating] = useState(false);

  return (
    <section className="panel anatomy-card">
      <div className="anatomy-heading">
        <h2>{title}</h2>
        <button
          type="button"
          className="icon-button"
          title="Rotate model"
          aria-label="Rotate model"
          onClick={() => {
            const orbit = controls.current;
            if (orbit) orbit.setAzimuthalAngle(orbit.getAzimuthalAngle() + Math.PI / 4);
          }}
        ><RotateCw size={18} /></button>
      </div>
      <div className="anatomy-canvas" role="group" aria-label="Interactive 3D human anatomy">
        <ViewerBoundary>
          <Canvas
            camera={{ position: [0, 0, 5], fov: 45 }}
            dpr={[1, 1.5]}
            frameloop={rotating ? 'always' : 'demand'}
            fallback={<AnatomyFallback />}
          >
            <directionalLight position={[1, 2, 4]} intensity={2.6} />
            <Suspense fallback={<Html center><p className="anatomy-loading" role="status">Loading model…</p></Html>}>
              <Stage environment={null} shadows={false} intensity={1.4} adjustCamera={1.05}>
                <AnatomyModel affectedOrgans={affectedOrgans} />
              </Stage>
            </Suspense>
            <ModelControls controls={controls} rotating={rotating} />
          </Canvas>
        </ViewerBoundary>
      </div>
      <div className="anatomy-caption">
        <p>Drag to rotate the model.</p>
        <label><input type="checkbox" checked={rotating} onChange={event => setRotating(event.target.checked)} /> Auto-rotate</label>
      </div>
    </section>
  );
}
