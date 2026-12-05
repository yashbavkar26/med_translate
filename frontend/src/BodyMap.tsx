import React, { useState } from 'react';

// --- ORGAN DEFINITIONS ---
export type OrganId = 'brain' | 'eyes' | 'lungs' | 'heart' | 'liver' | 'stomach' | 'kidneys' | 'intestines' | 'bones' | 'blood' | 'thyroid' | 'spleen' | 'pancreas' | 'bladder';

interface OrganMarker {
  id: OrganId;
  label: string;
  keywords: string[];
  /** Position as percentage from top-left of the image */
  x: number;
  y: number;
}

const ORGANS: OrganMarker[] = [
  {
    id: 'brain', label: 'Brain',
    keywords: ['brain', 'neurological', 'neuro', 'headache', 'migraine', 'seizure', 'concussion', 'stroke', 'cerebral', 'cognitive', 'memory', 'dizziness', 'vertigo', 'mental'],
    x: 50, y: 7
  },
  {
    id: 'eyes', label: 'Eyes',
    keywords: ['eye', 'vision', 'retina', 'optic', 'cataract', 'glaucoma', 'blindness', 'blurred vision', 'conjunctivitis', 'ocular'],
    x: 50, y: 12
  },
  {
    id: 'thyroid', label: 'Thyroid',
    keywords: ['thyroid', 'tsh', 'thyroxine', 't3', 't4', 'goiter', 'hypothyroid', 'hyperthyroid', 'thyroiditis'],
    x: 50, y: 24
  },
  {
    id: 'lungs', label: 'Lungs',
    keywords: ['lung', 'pulmonary', 'respiratory', 'breathing', 'cough', 'asthma', 'bronchitis', 'pneumonia', 'tuberculosis', 'tb', 'shortness of breath', 'wheezing', 'chest', 'oxygen saturation', 'spo2', 'copd'],
    x: 39, y: 48
  },
  {
    id: 'heart', label: 'Heart',
    keywords: ['heart', 'cardiac', 'cardio', 'cardiovascular', 'ecg', 'ekg', 'blood pressure', 'hypertension', 'cholesterol', 'ldl', 'hdl', 'triglycerides', 'arrhythmia', 'palpitation', 'chest pain', 'angina', 'myocardial'],
    x: 54, y: 48
  },
  {
    id: 'liver', label: 'Liver',
    keywords: ['liver', 'hepatic', 'hepatitis', 'bilirubin', 'sgpt', 'sgot', 'alt', 'ast', 'alkaline phosphatase', 'alp', 'ggt', 'jaundice', 'cirrhosis', 'fatty liver', 'liver function'],
    x: 42, y: 61
  },
  {
    id: 'stomach', label: 'Stomach',
    keywords: ['stomach', 'gastric', 'gastritis', 'acid', 'ulcer', 'nausea', 'vomiting', 'appetite', 'digestion', 'abdominal', 'abdomen', 'epigastric', 'bloating', 'indigestion'],
    x: 57, y: 63
  },
  {
    id: 'spleen', label: 'Spleen',
    keywords: ['spleen', 'splenic', 'splenomegaly', 'platelet', 'thrombocytopenia'],
    x: 64, y: 59
  },
  {
    id: 'pancreas', label: 'Pancreas',
    keywords: ['pancreas', 'pancreatic', 'insulin', 'glucose', 'blood sugar', 'diabetes', 'diabetic', 'hba1c', 'a1c', 'fasting glucose', 'glycated'],
    x: 50, y: 65
  },
  {
    id: 'kidneys', label: 'Kidneys',
    keywords: ['kidney', 'renal', 'nephro', 'creatinine', 'urea', 'bun', 'gfr', 'urine', 'urinary', 'proteinuria', 'dialysis', 'kidney stone', 'nephritis', 'electrolyte'],
    x: 38, y: 66
  },
  {
    id: 'intestines', label: 'Intestines',
    keywords: ['intestine', 'bowel', 'colon', 'rectal', 'ibs', 'colitis', 'crohn', 'diarrhea', 'constipation', 'abdominal pain', 'gut', 'celiac', 'digestive'],
    x: 50, y: 77
  },
  {
    id: 'bladder', label: 'Bladder',
    keywords: ['bladder', 'urination', 'uti', 'urinary tract', 'incontinence', 'cystitis'],
    x: 50, y: 91
  },
  {
    id: 'bones', label: 'Bones / Joints',
    keywords: ['bone', 'skeleton', 'fracture', 'osteoporosis', 'calcium', 'vitamin d', 'joint', 'arthritis', 'ortho', 'orthopedic', 'spine', 'spinal', 'back pain', 'knee', 'hip'],
    x: 62, y: 35
  },
  {
    id: 'blood', label: 'Blood',
    keywords: ['blood', 'hemoglobin', 'hb', 'hgb', 'rbc', 'wbc', 'platelet', 'anemia', 'iron', 'ferritin', 'mcv', 'mch', 'mchc', 'hematocrit', 'esr', 'crp', 'cbc', 'complete blood count', 'bleeding', 'clotting', 'coagulation', 'leukocyte', 'lymphocyte', 'neutrophil'],
    x: 50, y: 44
  },
];

// --- KEYWORD MATCHING ---
export function detectAffectedOrgans(text: string): OrganId[] {
  const lower = text.toLowerCase();
  const affected: OrganId[] = [];
  for (const organ of ORGANS) {
    for (const kw of organ.keywords) {
      if (lower.includes(kw)) {
        affected.push(organ.id);
        break;
      }
    }
  }
  return affected;
}

interface BodyMapProps {
  affectedOrgans: OrganId[];
}

const BodyMap: React.FC<BodyMapProps> = ({ affectedOrgans }) => {
  const [activeOrgan, setActiveOrgan] = useState<OrganId | null>(null);
  const [hoveredOrgan, setHoveredOrgan] = useState<OrganId | null>(null);
  const selected = ORGANS.find(organ => organ.id === (hoveredOrgan ?? activeOrgan));
  const affected = ORGANS.filter(organ => affectedOrgans.includes(organ.id));

  return (
    <div className="body-map">
      <h2>Affected body areas</h2>
      <div className="body-map-image">
        <img src="/realistic_body_map.png" alt="Human anatomy" loading="lazy" draggable={false} />
        {ORGANS.map(organ => {
          const flagged = affectedOrgans.includes(organ.id);
          return (
            <button
              key={organ.id}
              type="button"
              className="body-marker"
              data-affected={flagged}
              style={{ left: `${organ.x}%`, top: `${organ.y}%` }}
              aria-label={`${organ.label}${flagged ? ', mentioned in findings' : ''}`}
              aria-pressed={activeOrgan === organ.id}
              onMouseEnter={() => setHoveredOrgan(organ.id)}
              onMouseLeave={() => setHoveredOrgan(null)}
              onFocus={() => setHoveredOrgan(organ.id)}
              onBlur={() => setHoveredOrgan(null)}
              onClick={() => setActiveOrgan(current => current === organ.id ? null : organ.id)}
            />
          );
        })}
      </div>
      <p className="map-selection" aria-live="polite">{selected ? selected.label : 'Select a point on the map.'}</p>
      <ul className="body-regions" aria-label="Areas mentioned in the findings">
        {affected.map(organ => <li key={organ.id}>{organ.label}</li>)}
      </ul>
    </div>
  );
};

export default BodyMap;
