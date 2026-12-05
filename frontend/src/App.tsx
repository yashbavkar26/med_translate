import React, { useState, useEffect, ChangeEvent, useRef, Suspense } from 'react';
import { Upload, History, Settings, AlertTriangle, Shield, Send, Clock, CheckCircle, FileText, MessageSquare, Wifi, WifiOff, Leaf, Stethoscope, HelpCircle, Mic, MicOff, MapPin, User, ArrowRight, Activity, Plus } from 'lucide-react';
import { Brand, Dialog, EntryScreen, Preferences } from './Interface';
import BodyMap, { detectAffectedOrgans, type OrganId } from './BodyMap';
import { checkHealth, analyzeText, uploadReport, chatFollowUp, translateResult } from './api';

const AnatomyViewer = React.lazy(() => import('./AnatomyViewer'));

// --- TYPES & INTERFACES ---
interface MedicalResult {
  date: string;
  explanation: string;
  urgency: 'urgent' | 'soon' | 'self_care';
  uncertainty: string;
  safeNextSteps: string[];
  warningSigns: string[];
  doctorVisitGuidance: string;
  homeRemedies?: { remedy: string; instruction: string }[];
  affectedOrgans: OrganId[];
  sessionId?: string;
  safetyNotice?: string;
  healthScore?: number;
  patientInfo?: { name: string; age: string; gender: string; bloodType: string; weight: string };
  vitals?: { name: string; value: string; status: string; highlight: boolean }[];
}

interface ChatMessage {
  role: 'user' | 'assistant';
  content: string;
}

function urgencyToTriage(urgency: string): 'Red' | 'Yellow' | 'Green' {
  if (urgency === 'urgent') return 'Red';
  if (urgency === 'soon') return 'Yellow';
  return 'Green';
}

function tryParseJson(raw: string): Record<string, any> | null {
  if (!raw || !raw.trim()) return null;
  // 1. Try direct parse
  try { return JSON.parse(raw); } catch { /* continue */ }
  // 2. Strip markdown code fences (```json ... ``` or ``` ... ```)
  const fenceMatch = raw.match(/```(?:json)?\s*\n?([\s\S]*?)```/);
  if (fenceMatch) {
    try { return JSON.parse(fenceMatch[1].trim()); } catch { /* continue */ }
  }
  // 3. Extract first { ... } block
  const braceStart = raw.indexOf('{');
  const braceEnd = raw.lastIndexOf('}');
  if (braceStart !== -1 && braceEnd > braceStart) {
    try { return JSON.parse(raw.slice(braceStart, braceEnd + 1)); } catch { /* continue */ }
  }
  return null;
}

interface AccessibilitySettings {
  dyslexic: boolean;
  highContrast: boolean;
}

type Language = 'English' | 'Hindi' | 'Konkani' | 'Tamil';
type AppStep = 'landing' | 'preferences' | 'login' | 'dashboard';
type InputMode = 'pdf' | 'text';

const App: React.FC = () => {
  // --- STATE ---
  const [step, setStep] = useState<AppStep>('landing');
  const [showSettingsModal, setShowSettingsModal] = useState(false);
  const [currentTab, setCurrentTab] = useState<'analyze' | 'history' | 'specialists'>('analyze');
  const [inputMode, setInputMode] = useState<InputMode>('pdf');
  const [language, setLanguage] = useState<Language>('English');
  const [accessibility, setAccessibility] = useState<AccessibilitySettings>({ dyslexic: false, highContrast: false });
  const [isDark, setIsDark] = useState<boolean>(false);
  const [history, setHistory] = useState<Record<string, MedicalResult[]>>(() => {
    try {
      const saved = localStorage.getItem('medTranslateHistoryGrouped');
      return saved ? JSON.parse(saved) : {};
    } catch {
      return {};
    }
  });

  useEffect(() => {
    localStorage.setItem('medTranslateHistoryGrouped', JSON.stringify(history));
  }, [history]);

  const addToHistory = (r: MedicalResult) => {
    const pName = r.patientInfo?.name || 'Unknown Patient';
    setHistory(prev => ({
      ...prev,
      [pName]: [r, ...(prev[pName] || [])]
    }));
  };

  const [isAnalyzing, setIsAnalyzing] = useState<boolean>(false);
  const [result, setResult] = useState<MedicalResult | null>(null);
  const [symptomText, setSymptomText] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [backendOnline, setBackendOnline] = useState<boolean | null>(null);
  const [chatMessages, setChatMessages] = useState<ChatMessage[]>([]);
  const [chatInput, setChatInput] = useState('');
  const [isChatting, setIsChatting] = useState(false);
  const [isListening, setIsListening] = useState(false);
  const [userLocation, setUserLocation] = useState<{lat: number, lon: number} | null>(null);
  const [nearbyClinics, setNearbyClinics] = useState<{name: string, type: string, dist: string}[]>([]);
  const [loadingClinics, setLoadingClinics] = useState(false);

  // Patient Info Form
  const [showPatientForm, setShowPatientForm] = useState(false);
  const [patientName, setPatientName] = useState('');
  const [patientAge, setPatientAge] = useState('');
  const [patientWeight, setPatientWeight] = useState('');
  const [pendingFile, setPendingFile] = useState<File | null>(null);
  const [pendingMode, setPendingMode] = useState<'pdf' | 'text'>('pdf');

  const recognitionRef = useRef<any>(null);

  // --- LIVE GEOLOCATION ---
  useEffect(() => {
    if (navigator.geolocation) {
      navigator.geolocation.getCurrentPosition(
        (pos) => setUserLocation({ lat: pos.coords.latitude, lon: pos.coords.longitude }),
        () => setUserLocation({ lat: 15.4909, lon: 73.8278 }),
        { enableHighAccuracy: true, timeout: 10000 }
      );
    } else {
      setUserLocation({ lat: 15.4909, lon: 73.8278 });
    }
  }, []);

  // --- FETCH NEARBY CLINICS (Overpass API) ---
  useEffect(() => {
    if (!userLocation) return;
    setLoadingClinics(true);
    const { lat, lon } = userLocation;
    const radius = 5000; // 5 km
    const query = `[out:json][timeout:15];(node["amenity"~"hospital|clinic|doctors"](around:${radius},${lat},${lon});way["amenity"~"hospital|clinic|doctors"](around:${radius},${lat},${lon}););out body center 10;`;
    fetch(`https://overpass-api.de/api/interpreter?data=${encodeURIComponent(query)}`)
      .then(r => r.json())
      .then(data => {
        const results = (data.elements || [])
          .filter((el: any) => el.tags?.name)
          .map((el: any) => {
            const elLat = el.lat || el.center?.lat || lat;
            const elLon = el.lon || el.center?.lon || lon;
            const d = Math.sqrt(Math.pow(elLat - lat, 2) + Math.pow(elLon - lon, 2)) * 111;
            const typeMap: Record<string, string> = { hospital: 'Hospital', clinic: 'Clinic', doctors: 'Doctor' };
            return {
              name: el.tags.name,
              type: typeMap[el.tags.amenity] || 'Medical',
              dist: d.toFixed(1) + ' km'
            };
          })
          .sort((a: any, b: any) => parseFloat(a.dist) - parseFloat(b.dist))
          .slice(0, 8);
        setNearbyClinics(results);
      })
      .catch(() => setNearbyClinics([]))
      .finally(() => setLoadingClinics(false));
  }, [userLocation]);

  useEffect(() => {
    const speechWindow = window as typeof window & {
      SpeechRecognition?: new () => any;
      webkitSpeechRecognition?: new () => any;
    };
    const SpeechRecognition = speechWindow.SpeechRecognition || speechWindow.webkitSpeechRecognition;
    if (SpeechRecognition) {
      const recognition = new SpeechRecognition();
      recognitionRef.current = recognition;
      recognition.continuous = true;
      recognition.interimResults = true;

      recognition.onresult = (event: any) => {
        let transcript = '';
        for (let i = 0; i < event.results.length; i++) {
          transcript += event.results[i][0].transcript;
        }
        setSymptomText(transcript);
      };
      
      recognition.onerror = (event: any) => {
        console.error("Speech recognition error", event.error);
        setIsListening(false);
      };
      recognition.onend = () => setIsListening(false);
      return () => {
        recognition.onend = null;
        recognition.onerror = null;
        recognition.onresult = null;
        recognition.abort();
        recognitionRef.current = null;
      };
    }
  }, []);

  const toggleVoiceRecord = () => {
    if (!recognitionRef.current) return alert("Browser does not support Voice Recognition.");
    if (isListening) {
      recognitionRef.current.stop();
      setIsListening(false);
    } else {
      recognitionRef.current.start();
      setIsListening(true);
    }
  };

  // --- TRANSLATIONS (Updated with Input Mode Strings) ---
  const t: Record<Language, any> = {
    English: {
      welcome: "MedTranslate", subtitle: "Understand the language in your medical reports.",
      upload: "Upload Lab Report", triage: "Triage Status",
      history: "Medical History", analyze: "Analyze", next: "Next Steps",
      subtext: "Get plain-language summaries for any medical lab report PDF.",
      selectBtn: "SELECT REPORT", tools: "TOOLS", accessibilityTitle: "Accessibility Controls",
      highContrast: "High Contrast Mode", dyslexic: "Dyslexic Font",
      summary: "Your hemoglobin is 10.2 g/dL. This is slightly low, which can make you feel tired or short of breath.",
      advice: "Schedule a non-emergency appointment with your doctor this week.",
      typeSymptoms: "Type your symptoms", typePlaceholder: "Describe how you feel (e.g., chest pain, cough)...",
      submitSymptoms: "Analyze Symptoms",
      warningSigns: "Warning Signs", doctorGuidance: "Doctor Visit Guidance",
      homeRemedies: "Home Remedies", askFollowUp: "Ask Follow-up Questions",
      thinking: "Thinking...", chatPlaceholder: "Ask about your report...",
      // Medicare Dashboard
      patientInfo: "Patient Info", patientBody: "Patient Body", healthCondition: "Health Condition",
      medicalExtraction: "Report analysis", translationComplete: "Translation complete",
      computedViaTriage: "Computed from the triage category",
      // Specialists
      findSpecialists: "Find Specialists", specialistsTitle: "Local Specialists Directory",
      specialistsDesc: "Browse hospitals, clinics, and doctors near your location.",
      fetchingClinics: "Fetching nearby clinics...", noClinics: "No facilities found nearby.",
      liveLocation: "Live Location", scanning: "Scanning...", nearby: "Nearby",
      // Patient Form
      patientDetails: "Patient Details", patientFormDesc: "Enter the patient's information before proceeding with analysis.",
      fullName: "Full Name", age: "Age", weightKg: "Weight (kg)",
      proceedAnalysis: "PROCEED WITH ANALYSIS",
      // History
      noRecordsYet: "No Medical Records Yet", noRecordsDesc: "Upload a report or type symptoms to start building your patient history.",
      startAnalysis: "Start Analysis", record: "record", records: "records",
      // Emergency
      emergencyTitle: "Emergency Action Center", emergencyDesc: "Based on your condition, we strongly suggest visiting an emergency room immediately.",
      findHospitals: "Find Hospitals Nearby",
    },
    Hindi: {
      welcome: "मेडट्रांसलेट", subtitle: "एआई मेडिकल अनुवादक और ट्राइएज",
      upload: "लैब रिपोर्ट अपलोड करें", triage: "स्थिति",
      history: "चिकित्सा इतिहास", analyze: "विश्लेषण करें", next: "अगले कदम",
      subtext: "किसी भी मेडिकल लैब रिपोर्ट पीडीएफ के लिए सरल भाषा में सारांश प्राप्त करें।",
      selectBtn: "रिपोर्ट चुनें", tools: "उपकरण", accessibilityTitle: "एक्सेसिबिलिटी नियंत्रण",
      highContrast: "हाई कंट्रास्ट मोड", dyslexic: "डिस्लेक्सिक फ़ॉन्ट",
      summary: "आपका हीमोग्लोबिन 10.2 g/dL है। यह थोड़ा कम है, जिससे आप थकान या सांस फूलना महसूस कर सकते हैं।",
      advice: "इस सप्ताह अपने डॉक्टर के साथ एक गैर-आपातकालीन अपॉइंटमेंट शेड्यूल करें।",
      typeSymptoms: "अपने लक्षण लिखें", typePlaceholder: "बताएं कि आप कैसा महसूस कर रहे हैं...",
      submitSymptoms: "लक्षणों का विश्लेषण करें",
      warningSigns: "चेतावनी के संकेत", doctorGuidance: "डॉक्टर के पास जाने का मार्गदर्शन",
      homeRemedies: "घरेलू उपचार", askFollowUp: "अनुवर्ती प्रश्न पूछें",
      thinking: "सोच रहा है...", chatPlaceholder: "अपनी रिपोर्ट के बारे में पूछें...",
      // Medicare Dashboard
      patientInfo: "रोगी जानकारी", patientBody: "रोगी शरीर", healthCondition: "स्वास्थ्य स्थिति",
      medicalExtraction: "चिकित्सा निष्कर्ष", translationComplete: "अनुवाद पूर्ण",
      computedViaTriage: "ट्राइएज मैट्रिक्स द्वारा गणना",
      // Specialists
      findSpecialists: "विशेषज्ञ खोजें", specialistsTitle: "स्थानीय विशेषज्ञ निर्देशिका",
      specialistsDesc: "आपके क्षेत्र में प्रमाणित डॉक्टर और क्लीनिक खोजें।",
      fetchingClinics: "नज़दीकी क्लीनिक खोज रहे हैं...", noClinics: "पास में कोई सुविधा नहीं मिली।",
      liveLocation: "लाइव स्थान", scanning: "स्कैनिंग...", nearby: "पास में",
      // Patient Form
      patientDetails: "रोगी विवरण", patientFormDesc: "विश्लेषण से पहले रोगी की जानकारी दर्ज करें।",
      fullName: "पूरा नाम", age: "आयु", weightKg: "वज़न (किग्रा)",
      proceedAnalysis: "विश्लेषण जारी रखें",
      // History
      noRecordsYet: "अभी तक कोई मेडिकल रिकॉर्ड नहीं", noRecordsDesc: "अपना रोगी इतिहास बनाने के लिए एक रिपोर्ट अपलोड करें या लक्षण टाइप करें।",
      startAnalysis: "विश्लेषण शुरू करें", record: "रिकॉर्ड", records: "रिकॉर्ड",
      // Emergency
      emergencyTitle: "आपातकालीन कार्य केंद्र", emergencyDesc: "आपकी स्थिति के आधार पर, हम तुरंत आपातकालीन कक्ष जाने का सुझाव देते हैं।",
      findHospitals: "पास के अस्पताल खोजें",
    },
    Konkani: {
      welcome: "मेडट्रांसलेट", subtitle: "एआय वैजकी अणकारपी आनी ट्रायज",
      upload: "लॅब रिपोर्ट अपलोड करा", triage: "स्थिती",
      history: "वैद्यकीय इतिहास", analyze: "तपासणी करा", next: "पुढील पावले",
      subtext: "खंयचेय मेडिकल लॅब रिपोर्ट पीडीएफ खातीर साद्या भाशेंत सारांश मेळयात।",
      selectBtn: "रिपोर्ट वेंचून काढा", tools: "साधनां", accessibilityTitle: "एक्सेसिबिलिटी नियंत्रण",
      highContrast: "हाय कंट्रास्ट मोड", dyslexic: "डिस्लेक्सिक फॉन्ट",
      summary: "तुमचो हीमोग्लोबिन 10.2 g/dL आसा। हो थोडो उणो आसा, जाका लागून तुमकां थकवो येवंक शकता।",
      advice: "ह्या सप्तकांत तुमच्या डॉक्टरांकडे एक अपॉइंटमेंट बुक करात।",
      typeSymptoms: "तुमचीं लक्षणां बरयात", typePlaceholder: "तुमकां कशें दिसता तें सांगात...",
      submitSymptoms: "लक्षणांची तपासणी करा",
      warningSigns: "शिटकावणेचे संकेत", doctorGuidance: "डॉक्टराकडे वचपाचे मार्गदर्शन",
      homeRemedies: "घरगुती उपाय", askFollowUp: "उपरांतचे प्रस्न विचारात",
      thinking: "शोक करता...", chatPlaceholder: "तुमच्या रिपोर्टाबद्दल विचारात...",
      // Medicare Dashboard
      patientInfo: "दुयेंती माहिती", patientBody: "दुयेंत्याचें कूड", healthCondition: "भलायकेची स्थिती",
      medicalExtraction: "वैजकी निश्कर्श", translationComplete: "अणकार पुराय",
      computedViaTriage: "ट्रायज मॅट्रिक्स वरवीं गणना",
      // Specialists
      findSpecialists: "तज्ञ सोदात", specialistsTitle: "स्थानीक तज्ञ निर्देशिका",
      specialistsDesc: "तुमच्या वाठारांत प्रमाणित दोतोर आनी क्लिनिक सोदात।",
      fetchingClinics: "लागींच्या क्लिनिक सोदतात...", noClinics: "लागीं कसलीय सुविधा मेळ्ळी ना।",
      liveLocation: "लायव्ह स्थान", scanning: "स्कॅनिंग...", nearby: "लागीं",
      // Patient Form
      patientDetails: "दुयेंती तपशील", patientFormDesc: "तपासणे आदीं दुयेंत्याची माहिती भरात।",
      fullName: "पुराय नांव", age: "पिराय", weightKg: "वजन (किग्रॅ)",
      proceedAnalysis: "तपासणी सुरू करात",
      // History
      noRecordsYet: "अजून कसलेच वैजकी रेकॉर्ड नात", noRecordsDesc: "तुमचो दुयेंत इतिहास बांदपाक एक रिपोर्ट अपलोड करात.",
      startAnalysis: "तपासणी सुरू करात", record: "रेकॉर्ड", records: "रेकॉर्ड",
      // Emergency
      emergencyTitle: "आपत्कालीन कार्य केंद्र", emergencyDesc: "तुमच्या परिस्थिती प्रमाणें, आमी तातडीन ER वच्चें सुचयतात.",
      findHospitals: "लागींचे इस्पितळ सोदात",
    },
    Tamil: {
      welcome: "மெட்டிரான்ஸ்லேட்", subtitle: "AI மருத்துவ மொழிபெயர்ப்பாளர் & ட்ரைஏஜ்",
      upload: "ஆய்வக அறிக்கையைப் பதிவேற்றவும்", triage: "ட்ரைஏஜ் நிலை",
      history: "மருத்துவ வரலாறு", analyze: "பகுப்பாய்வு", next: "அடுத்த கட்டங்கள்",
      subtext: "எந்தவொரு மருத்துவ ஆய்வக அறிக்கை PDF க்கும் எளிய மொழி சுருக்கத்தைப் பெறுங்கள்.",
      selectBtn: "அறிக்கையைத் தேர்ந்தெடுக்கவும்", tools: "கருவிகள்", accessibilityTitle: "அணுகல்தன்மை கட்டுப்பாடுகள்",
      highContrast: "உயர்ந்த மாறுபாடு முறை", dyslexic: "டிஸ்லெக்சிக் எழுத்துரு",
      summary: "உங்கள் ஹீமோகுளோபின் 10.2 g/dL ஆகும். இது சற்று குறைவாக உள்ளது, இது உங்களை சோர்வாக உணரச் செய்யும்.",
      advice: "இந்த வாரம் உங்கள் மருத்துவருடன் ஒரு சந்திப்பைத் திட்டமிடுங்கள்.",
      typeSymptoms: "உங்கள் அறிகுறிகளை தட்டச்சு செய்யவும்", typePlaceholder: "நீங்கள் எப்படி உணருகிறீர்கள் என்று விவரிக்கவும்...",
      submitSymptoms: "அறிகுறிகளை பகுப்பாய்வு செய்யவும்",
      warningSigns: "எச்சரிக்கை அறிகுறிகள்", doctorGuidance: "மருத்துவர் சந்திப்பு வழிகாட்டுதல்",
      homeRemedies: "வீட்டு வைத்தியம்", askFollowUp: "பின்தொடர்தல் கேள்விகளைக் கேளுங்கள்",
      thinking: "சிந்திக்கிறது...", chatPlaceholder: "உங்கள் அறிக்கை பற்றி கேளுங்கள்...",
      // Medicare Dashboard
      patientInfo: "நோயாளி தகவல்", patientBody: "நோயாளி உடல்", healthCondition: "உடல்நிலை",
      medicalExtraction: "மருத்துவ பிரித்தெடுப்பு", translationComplete: "மொழிபெயர்ப்பு முடிந்தது",
      computedViaTriage: "ட்ரைஏஜ் மூலம் கணக்கிடப்பட்டது",
      // Specialists
      findSpecialists: "நிபுணர்களைக் கண்டறிக", specialistsTitle: "உள்ளூர் நிபுணர் கோப்பகம்",
      specialistsDesc: "உங்கள் பகுதியில் சான்றளிக்கப்பட்ட மருத்துவர்கள் மற்றும் கிளினிக்களைக் கண்டறியுங்கள்.",
      fetchingClinics: "அருகிலுள்ள கிளினிக்களைத் தேடுகிறது...", noClinics: "அருகில் வசதிகள் எதுவும் கிடைக்கவில்லை.",
      liveLocation: "நேரடி இருப்பிடம்", scanning: "ஸ்கேன் செய்கிறது...", nearby: "அருகில்",
      // Patient Form
      patientDetails: "நோயாளி விவரங்கள்", patientFormDesc: "பகுப்பாய்வுக்கு முன் நோயாளியின் தகவலை உள்ளிடவும்.",
      fullName: "முழுப் பெயர்", age: "வயது", weightKg: "எடை (கிலோ)",
      proceedAnalysis: "பகுப்பாய்வைத் தொடரவும்",
      // History
      noRecordsYet: "இதுவரை மருத்துவ பதிவுகள் இல்லை", noRecordsDesc: "நோயாளி வரலாற்றை உருவாக்க ஒரு அறிக்கையைப் பதிவேற்றவும்.",
      startAnalysis: "பகுப்பாய்வைத் தொடங்கு", record: "பதிவு", records: "பதிவுகள்",
      // Emergency
      emergencyTitle: "அவசரகால நடவடிக்கை மையம்", emergencyDesc: "உங்கள் நிலையின் அடிப்படையில், உடனடியாக ER சென்று பரிசோதிக்க பரிந்துரைக்கிறோம்.",
      findHospitals: "அருகிலுள்ள மருத்துவமனைகளைக் கண்டறிக",
    }
  };

  useEffect(() => {
    const root = window.document.documentElement;
    root.classList.toggle('dark', isDark);
    root.lang = { English: 'en', Hindi: 'hi', Konkani: 'kok', Tamil: 'ta' }[language];
    if (accessibility.highContrast) root.classList.add('high-contrast'); else root.classList.remove('high-contrast');
    if (accessibility.dyslexic) root.classList.add('dyslexic-font'); else root.classList.remove('dyslexic-font');
  }, [isDark, accessibility, language]);

  // --- HEALTH CHECK ON MOUNT ---
  useEffect(() => {
    checkHealth()
      .then((h) => setBackendOnline(h.ok))
      .catch(() => setBackendOnline(false));
  }, []);

  // --- HELPERS ---
  const VALID_ORGANS: OrganId[] = ['brain', 'eyes', 'lungs', 'heart', 'liver', 'stomach', 'kidneys', 'intestines', 'bones', 'blood', 'thyroid', 'spleen', 'pancreas', 'bladder'];

  function buildResult(parsed: Record<string, any>, sourceText: string, sessionId?: string, safetyNotice?: string): MedicalResult {
    // Use LLM-provided body parts, filtering to valid organ IDs; fall back to keyword detection
    let organs: OrganId[] = [];
    if (Array.isArray(parsed.affectedBodyParts) && parsed.affectedBodyParts.length > 0) {
      organs = parsed.affectedBodyParts.filter((p: string) => VALID_ORGANS.includes(p as OrganId)) as OrganId[];
    }
    if (organs.length === 0) {
      organs = detectAffectedOrgans(sourceText + ' ' + (parsed.explanation || ''));
    }

    return {
      date: new Date().toLocaleDateString(),
      explanation: parsed.explanation || 'No explanation returned.',
      urgency: (['urgent', 'soon', 'self_care'].includes(parsed.urgency) ? parsed.urgency : 'soon') as MedicalResult['urgency'],
      uncertainty: parsed.uncertainty || '',
      safeNextSteps: Array.isArray(parsed.safeNextSteps) ? parsed.safeNextSteps : [],
      warningSigns: Array.isArray(parsed.warningSigns) ? parsed.warningSigns : [],
      doctorVisitGuidance: parsed.doctorVisitGuidance || '',
      homeRemedies: Array.isArray(parsed.homeRemedies) ? parsed.homeRemedies : undefined,
      affectedOrgans: organs,
      sessionId,
      safetyNotice,
      healthScore: parsed.urgency === 'urgent' ? 34 : parsed.urgency === 'soon' ? 68 : 96,
      patientInfo: parsed.patientInfo,
      vitals: Array.isArray(parsed.vitals) ? parsed.vitals : [],
    };
  }

  // --- LIVE TRANSLATION ---
  useEffect(() => {
    // If the user changes language and we have a current result, dynamically translate it!
    if (result && !isAnalyzing) {
      const reTranslate = async () => {
        setIsAnalyzing(true);
        try {
          const res = await translateResult(result, language);
          if (res && res.result) {
            // Preserve Medicare fields that the translation endpoint doesn't know about
            const translated = {
              ...(res.result as MedicalResult),
              healthScore: result.healthScore,
              patientInfo: result.patientInfo,
              vitals: result.vitals,
              affectedOrgans: result.affectedOrgans,
            };
            setResult(translated);
          }
        } catch(err) {
          console.warn("[MedTranslate] live re-translation failed", err);
        } finally {
          setIsAnalyzing(false);
        }
      };
      reTranslate();
    }
  }, [language]);


  // --- ANALYZE (text mode, intercepted by patient form) ---
  const triggerSymptomAnalysis = () => {
    if (!symptomText.trim()) return;
    setPendingMode('text');
    setShowPatientForm(true);
  };

  const executeAnalysis = async () => {
    setShowPatientForm(false);
    setIsAnalyzing(true);
    setError(null);
    setChatMessages([]);
    try {
      const data = await analyzeText(symptomText, language);
      const parsed = tryParseJson(data.response);
      if (!parsed) throw new Error('Invalid response from the AI model. Please try again.');
      const r = buildResult(parsed, symptomText, undefined, data.safetyNotice);
      r.patientInfo = { name: patientName || 'Unknown', age: patientAge ? patientAge + ' years old' : '', gender: '', bloodType: '', weight: patientWeight ? patientWeight + ' kg' : '' };
      setResult(r);
      addToHistory(r);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Analysis failed. Is the backend running?');
    } finally {
      setIsAnalyzing(false);
    }
  };

  // --- UPLOAD PDF (intercepted by patient form) ---
  const handleFileUpload = (e: ChangeEvent<HTMLInputElement>) => {
    if (!e.target.files?.[0]) return;
    setPendingFile(e.target.files[0]);
    e.target.value = '';
    setPendingMode('pdf');
    setShowPatientForm(true);
  };

  const executeUpload = async () => {
    if (!pendingFile) return;
    setShowPatientForm(false);
    setIsAnalyzing(true);
    setError(null);
    setChatMessages([]);
    try {
      const data = await uploadReport(pendingFile, language);
      const parsed = tryParseJson(data.response);
      if (!parsed) throw new Error('Invalid response from the AI model. Please try again.');
      const r = buildResult(parsed, data.response, data.sessionId, data.safetyNotice);
      r.patientInfo = { name: patientName || 'Unknown', age: patientAge ? patientAge + ' years old' : '', gender: '', bloodType: '', weight: patientWeight ? patientWeight + ' kg' : '' };
      setResult(r);
      addToHistory(r);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Upload failed. Is the backend running?');
    } finally {
      setIsAnalyzing(false);
      setPendingFile(null);
    }
  };

  // --- CHAT FOLLOW-UP ---
  const sendChatMessage = async () => {
    if (!chatInput.trim() || !result?.sessionId || isChatting) return;
    const userMsg = chatInput.trim();
    setChatInput('');
    setChatMessages(prev => [...prev, { role: 'user', content: userMsg }]);
    setIsChatting(true);
    try {
      const data = await chatFollowUp(result.sessionId, userMsg);
      const parsed = tryParseJson(data.response);
      const reply = parsed?.explanation || data.response || 'No response.';
      setChatMessages(prev => [...prev, { role: 'assistant', content: reply }]);
    } catch (err) {
      setChatMessages(prev => [...prev, { role: 'assistant', content: `Error: ${err instanceof Error ? err.message : 'Chat failed.'}` }]);
    } finally {
      setIsChatting(false);
    }
  };

  const copy = t[language];
  const fileInput = useRef<HTMLInputElement>(null);
  const preferences = (
    <Preferences
      language={language}
      onLanguage={value => setLanguage(value as Language)}
      isDark={isDark}
      onAppearance={() => setIsDark(value => !value)}
      dyslexic={accessibility.dyslexic}
      dyslexicLabel={copy.dyslexic}
      onDyslexic={() => setAccessibility(prev => ({ ...prev, dyslexic: !prev.dyslexic }))}
      highContrast={accessibility.highContrast}
      highContrastLabel={copy.highContrast}
      onHighContrast={() => setAccessibility(prev => ({ ...prev, highContrast: !prev.highContrast }))}
    />
  );

  if (step !== 'dashboard') {
    return (
      <EntryScreen
        step={step}
        onBack={() => setStep(step === 'login' ? 'preferences' : 'landing')}
        onNext={() => setStep(step === 'landing' ? 'preferences' : step === 'preferences' ? 'login' : 'dashboard')}
        subtitle={copy.subtitle}
        language={language}
        isDark={isDark}
        onAppearance={() => setIsDark(value => !value)}
      >
        {preferences}
      </EntryScreen>
    );
  }

  const navigation = [
    { id: 'analyze', label: copy.analyze, icon: FileText },
    { id: 'history', label: copy.history, icon: History },
    { id: 'specialists', label: copy.findSpecialists, icon: Stethoscope },
  ] as const;
  const visibleResult = isAnalyzing ? null : result;
  const triage = visibleResult ? urgencyToTriage(visibleResult.urgency) : null;
  const tabs = [
    { id: 'pdf', label: copy.upload, icon: FileText },
    { id: 'text', label: copy.typeSymptoms, icon: MessageSquare },
  ] as const;

  return (
    <>
      <header className="workspace-header">
        <div className="frame header-content">
          <Brand onClick={() => setStep('landing')} />
          <nav className="workspace-nav" aria-label="Workspace">
            {navigation.map(({ id, label, icon: Icon }) => (
              <button key={id} type="button" aria-current={currentTab === id ? 'page' : undefined} onClick={() => setCurrentTab(id)}>
                <Icon size={17} aria-hidden="true" /> {label}
              </button>
            ))}
          </nav>
          <div className="header-actions">
            {backendOnline !== null && (
              <span className="connection" data-online={backendOnline} title={backendOnline ? 'Backend connected' : 'Backend offline'}>
                {backendOnline ? <Wifi size={15} /> : <WifiOff size={15} />}
                <span>{backendOnline ? 'Online' : 'Offline'}</span>
              </span>
            )}
            <button type="button" className="icon-button" aria-label="Preferences" onClick={() => setShowSettingsModal(true)}>
              <Settings size={20} />
            </button>
          </div>
        </div>
      </header>

      <main className="frame workspace">
        {currentTab === 'analyze' && (
          <>
            <header className="page-heading">
              <div>
                <h1>{visibleResult ? copy.medicalExtraction : language === 'English' ? 'Understand your report' : copy.analyze}</h1>
                <p>{visibleResult ? `${copy.translationComplete} · ${language}` : language === 'English' ? 'Upload a lab report or describe what you’re feeling.' : copy.subtext}</p>
              </div>
              {visibleResult && (
                <button type="button" className="button secondary" onClick={() => {
                  setResult(null);
                  setError(null);
                  setChatMessages([]);
                  setChatInput('');
                }}>
                  <Plus size={18} /> {copy.startAnalysis}
                </button>
              )}
            </header>

            <div className="analysis-layout">
              <div className="section-stack">
                {error && !isAnalyzing && <div className="notice error" role="alert"><AlertTriangle size={19} /> {error}</div>}
                {visibleResult && triage ? (
                  <>
                    {visibleResult.safetyNotice && <div className="notice"><Shield size={18} /> {visibleResult.safetyNotice}</div>}
                    <section className="panel result-summary">
                      <div className="result-heading">
                        <h2>{language === 'English' ? 'Plain-language explanation' : copy.medicalExtraction}</h2>
                        <span className="triage" data-triage={triage}><AlertTriangle size={15} /> {copy.triage} · {triage}</span>
                      </div>
                      <p className="explanation">{visibleResult.explanation}</p>
                      {visibleResult.uncertainty && <div className="notice"><HelpCircle size={17} /> {visibleResult.uncertainty}</div>}
                      {visibleResult.safeNextSteps.length > 0 && (
                        <section className="result-detail">
                          <h3>{copy.next}</h3>
                          <ul>{visibleResult.safeNextSteps.map((item, index) => <li key={index}><CheckCircle size={17} /> {item}</li>)}</ul>
                        </section>
                      )}
                      {visibleResult.warningSigns.length > 0 && (
                        <section className="result-detail warning">
                          <h3>{copy.warningSigns}</h3>
                          <ul>{visibleResult.warningSigns.map((item, index) => <li key={index}><AlertTriangle size={17} /> {item}</li>)}</ul>
                        </section>
                      )}
                      {visibleResult.doctorVisitGuidance && (
                        <section className="result-detail">
                          <h3><Stethoscope size={17} /> {copy.doctorGuidance}</h3>
                          <p>{visibleResult.doctorVisitGuidance}</p>
                        </section>
                      )}
                    </section>
                    {!!visibleResult.homeRemedies?.length && (
                      <section className="panel result-summary">
                        <h2><Leaf size={20} /> {copy.homeRemedies}</h2>
                        {visibleResult.homeRemedies.map(({ remedy, instruction }, index) => (
                          <div key={index} className="result-detail"><h3>{remedy}</h3><p>{instruction}</p></div>
                        ))}
                      </section>
                    )}
                    {visibleResult.sessionId && (
                      <section className="panel result-summary">
                        <h2><MessageSquare size={20} /> {copy.askFollowUp}</h2>
                        <div className="chat-log" role="log" aria-label={copy.askFollowUp}>
                          {chatMessages.map((message, index) => <p key={index} data-role={message.role}>{message.content}</p>)}
                          {isChatting && <p role="status">{copy.thinking}</p>}
                        </div>
                        <form className="chat-form" onSubmit={event => { event.preventDefault(); void sendChatMessage(); }}>
                          <input aria-label={copy.askFollowUp} value={chatInput} onChange={event => setChatInput(event.target.value)} placeholder={copy.chatPlaceholder} />
                          <button className="button primary" aria-label="Send question" disabled={!chatInput.trim() || isChatting}><Send size={18} /></button>
                        </form>
                      </section>
                    )}
                  </>
                ) : (
                  <section className="panel composer" aria-busy={isAnalyzing}>
                    <div className="mode-switch" role="group" aria-label="Analysis input">
                      {tabs.map(({ id, label, icon: Icon }) => (
                        <button key={id} type="button" aria-pressed={inputMode === id} onClick={() => setInputMode(id)} disabled={isAnalyzing}>
                          <Icon size={17} aria-hidden="true" /> {label}
                        </button>
                      ))}
                    </div>
                    {inputMode === 'pdf' ? (
                      <div className="upload-area">
                        <span className="surface-icon"><Upload size={25} /></span>
                        <h2>{copy.upload}</h2>
                        <p>{copy.subtext}</p>
                        <input ref={fileInput} type="file" onChange={handleFileUpload} hidden aria-label={copy.selectBtn} accept=".pdf,application/pdf" />
                        <button type="button" className="button primary" disabled={isAnalyzing} onClick={() => fileInput.current?.click()}>
                          <FileText size={18} /> {language === 'English' ? 'Choose PDF' : copy.selectBtn}
                        </button>
                      </div>
                    ) : (
                      <div className="text-area">
                        <label className="field">{copy.typeSymptoms}
                          <textarea rows={6} placeholder={copy.typePlaceholder} value={symptomText} onChange={event => setSymptomText(event.target.value)} disabled={isAnalyzing} />
                        </label>
                        <div className="text-actions">
                          <button type="button" className="button secondary" onClick={toggleVoiceRecord} aria-pressed={isListening} disabled={isAnalyzing}>
                            {isListening ? <MicOff size={18} /> : <Mic size={18} />} {isListening ? 'Stop dictation' : 'Dictate'}
                          </button>
                          <button type="button" className="button primary" onClick={triggerSymptomAnalysis} disabled={!symptomText.trim() || isAnalyzing}>
                            {copy.submitSymptoms} <ArrowRight size={17} />
                          </button>
                        </div>
                      </div>
                    )}
                    {isAnalyzing && <p className="composer-status" role="status"><span className="spinner" /> Analyzing your report…</p>}
                  </section>
                )}
              </div>

              <aside className="section-stack">
                {visibleResult?.patientInfo && (
                  <section className="panel patient-card">
                    <h2>{copy.patientInfo}</h2>
                    <div className="patient-name"><span className="surface-icon"><User size={21} /></span><strong>{visibleResult.patientInfo.name}</strong></div>
                    <p>{[visibleResult.patientInfo.gender, visibleResult.patientInfo.age, visibleResult.patientInfo.weight, visibleResult.patientInfo.bloodType].filter(Boolean).join(' · ')}</p>
                    {triage && visibleResult.healthScore !== undefined && (
                      <div className="triage-reading" data-triage={triage}>
                        <span>{language === 'English' ? 'Triage indicator' : copy.healthCondition} · {triage}</span>
                        <progress value={visibleResult.healthScore} max={100} aria-label={copy.computedViaTriage} />
                        <small>{copy.computedViaTriage}</small>
                      </div>
                    )}
                  </section>
                )}
                <Suspense fallback={<div className="panel anatomy-canvas anatomy-loading" role="status">Loading anatomy viewer…</div>}>
                  <AnatomyViewer title={language === 'English' ? 'Anatomy viewer' : copy.patientBody} affectedOrgans={visibleResult?.affectedOrgans ?? []} />
                </Suspense>

                {!!visibleResult?.vitals?.length && (
                  <section className="panel patient-card">
                    <h2><Activity size={19} /> Vitals</h2>
                    <dl className="vital-list">{visibleResult.vitals.map((vital, index) => (
                      <div key={index}><dt>{vital.name}</dt><dd data-highlight={vital.highlight}>{vital.value}{vital.status && <small>{vital.status}</small>}</dd></div>
                    ))}</dl>
                  </section>
                )}
                {!!visibleResult?.affectedOrgans.length && <section className="panel patient-card"><BodyMap affectedOrgans={visibleResult.affectedOrgans} /></section>}
              </aside>
            </div>
          </>
        )}

        {currentTab === 'history' && (
          <>
            <header className="page-heading"><h1>{copy.history}</h1></header>
            <div className="section-stack">
              {Object.keys(history).length === 0 ? (
                <section className="panel empty-state">
                  <span className="surface-icon"><History size={24} /></span>
                  <h2>{copy.noRecordsYet}</h2><p>{copy.noRecordsDesc}</p>
                  <button className="button primary" onClick={() => setCurrentTab('analyze')}>{copy.startAnalysis} <ArrowRight size={18} /></button>
                </section>
              ) : Object.entries(history).map(([name, items]) => (
                <section key={name} className="panel history-card">
                  <div className="history-heading"><span className="surface-icon" aria-hidden="true">{name.charAt(0).toUpperCase()}</span>
                    <div><h2>{name}</h2><p>{items.length} {items.length === 1 ? copy.record : copy.records}</p></div>
                  </div>
                  <ul>{items.map((item, index) => {
                    const status = urgencyToTriage(item.urgency);
                    return <li key={index}><Clock size={17} /><div><strong>{item.date}</strong><p>{item.explanation}</p></div><span className="triage" data-triage={status}>{status}</span></li>;
                  })}</ul>
                </section>
              ))}
            </div>
          </>
        )}

        {currentTab === 'specialists' && (
          <>
            <header className="page-heading"><div><h1>{copy.specialistsTitle}</h1><p>{copy.specialistsDesc}</p></div></header>
            <section className="panel directory">
              <div className="directory-list">
                <h2><MapPin size={18} /> {copy.findSpecialists}</h2>
                {loadingClinics && <p role="status">{copy.fetchingClinics}</p>}
                {!loadingClinics && nearbyClinics.length === 0 && <p>{copy.noClinics}</p>}
                <ul>{nearbyClinics.map((clinic, index) => <li key={index}><strong>{clinic.name}</strong><p>{clinic.type} · {clinic.dist}</p></li>)}</ul>
              </div>
              <div className="directory-map">
                {userLocation ? (
                  <iframe
                    title={copy.specialistsTitle}
                    src={`https://www.openstreetmap.org/export/embed.html?bbox=${userLocation.lon - 0.05}%2C${userLocation.lat - 0.05}%2C${userLocation.lon + 0.05}%2C${userLocation.lat + 0.05}&layer=mapnik&marker=${userLocation.lat}%2C${userLocation.lon}`}
                  />
                ) : <p role="status">{copy.scanning}</p>}
              </div>
            </section>
          </>
        )}
      </main>

      {showSettingsModal && (
        <Dialog title="Preferences" onClose={() => setShowSettingsModal(false)}>
          {preferences}
          <button type="button" className="button primary" onClick={() => setShowSettingsModal(false)}>Done</button>
        </Dialog>
      )}
      {showPatientForm && (
        <Dialog title={copy.patientDetails} onClose={() => { setShowPatientForm(false); setPendingFile(null); }}>
          <p>{copy.patientFormDesc}</p>
          {pendingFile && <div className="notice"><FileText size={17} /> {pendingFile.name}</div>}
          <form className="patient-form" onSubmit={event => {
            event.preventDefault();
            if (!patientName.trim()) return;
            void (pendingMode === 'pdf' ? executeUpload() : executeAnalysis());
          }}>
            <label className="field">{copy.fullName} <input autoFocus type="text" value={patientName} onChange={event => setPatientName(event.target.value)} required /></label>
            <div className="form-grid">
              <label className="field">{copy.age}<input type="number" value={patientAge} onChange={event => setPatientAge(event.target.value)} /></label>
              <label className="field">{copy.weightKg}<input type="number" value={patientWeight} onChange={event => setPatientWeight(event.target.value)} /></label>
            </div>
            <button className="button primary" disabled={!patientName.trim()}>{copy.proceedAnalysis} <ArrowRight size={17} /></button>
          </form>
        </Dialog>
      )}
    </>
  );
};

export default App;
