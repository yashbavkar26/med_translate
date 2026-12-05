import { useEffect, useRef, type ReactNode } from 'react';
import { ArrowLeft, ArrowRight, FileText, HeartPulse, History, Moon, Stethoscope, Sun, X } from 'lucide-react';

export function Brand({ onClick }: { onClick: () => void }) {
  return (
    <button type="button" className="brand" onClick={onClick}>
      <span className="brand-mark"><HeartPulse size={20} aria-hidden="true" /></span>
      MedTranslate
    </button>
  );
}

interface EntryProps {
  step: 'landing' | 'preferences' | 'login';
  onBack: () => void;
  onNext: () => void;
  subtitle: string;
  language: string;
  onAppearance: () => void;
  isDark: boolean;
  children: ReactNode;
}

export function EntryScreen({ step, onBack, onNext, subtitle, language, onAppearance, isDark, children }: EntryProps) {
  const title = useRef<HTMLHeadingElement>(null);
  useEffect(() => {
    title.current?.focus();
  }, [step]);

  return (
    <div className="entry">
      <header className="entry-header">
        <div className="frame header-content">
          <Brand onClick={onBack} />
          <button type="button" className="icon-button" onClick={onAppearance} aria-label={isDark ? 'Use light appearance' : 'Use dark appearance'}>
            {isDark ? <Sun size={19} /> : <Moon size={19} />}
          </button>
        </div>
      </header>
      {step === 'landing' ? (
        <main className="frame landing">
          <section className="landing-copy">
            <h1 ref={title} tabIndex={-1}>Medical reports,<br /><em>made clearer.</em></h1>
            <p>{language === 'English' ? 'Upload a lab report or describe your symptoms for a plain-language explanation.' : subtitle}</p>
            <button type="button" className="button primary" onClick={onNext}>Get started <ArrowRight size={19} /></button>
            <ul className="landing-tools">
              <li><FileText size={17} /> Report analysis</li>
              <li><History size={17} /> Medical history</li>
              <li><Stethoscope size={17} /> Find specialists</li>
            </ul>
          </section>
          <div className="landing-art" aria-hidden="true">
            <div className="art-ring art-ring-outer" />
            <div className="art-ring art-ring-inner" />
            <div className="report-sheet">
              <div className="sheet-top"><FileText size={21} /><span>PDF</span></div>
              <strong>Lab report</strong>
              <div className="sheet-table">
                <i /><i /><i /><i />
              </div>
            </div>
            <div className="summary-sheet">
              <span className="sheet-icon"><HeartPulse size={20} /></span>
              <div><strong>Plain-language summary</strong><div className="summary-lines"><i /><i /></div></div>
            </div>
          </div>
        </main>
      ) : (
        <main className="entry-form-wrap">
          <section className="panel entry-form">
            <button type="button" className="back-button" onClick={onBack}><ArrowLeft size={17} /> Back</button>
            {step === 'preferences' ? (
              <>
                <h1 ref={title} tabIndex={-1}>Set your preferences</h1>
                <p>Choose how MedTranslate looks and which language it uses.</p>
                {children}
                <button type="button" className="button primary" onClick={onNext}>Save and continue <ArrowRight size={18} /></button>
              </>
            ) : (
              <>
                <h1 ref={title} tabIndex={-1}>Sign in</h1>
                <p>Continue to your workspace in {language}.</p>
                <form onSubmit={event => { event.preventDefault(); onNext(); }}>
                  <label className="field">Username<input autoComplete="username" name="username" type="text" /></label>
                  <label className="field">Password<input autoComplete="current-password" name="password" type="password" /></label>
                  <button className="button primary" type="submit">Enter dashboard <ArrowRight size={18} /></button>
                </form>
              </>
            )}
          </section>
        </main>
      )}
    </div>
  );
}

interface PreferencesProps {
  language: string;
  onLanguage: (language: string) => void;
  isDark: boolean;
  onAppearance: () => void;
  dyslexic: boolean;
  dyslexicLabel: string;
  onDyslexic: () => void;
  highContrast: boolean;
  highContrastLabel: string;
  onHighContrast: () => void;
}

export function Preferences(props: PreferencesProps) {
  return (
    <div className="preference-list">
      <label className="preference-row">
        Language
        <select value={props.language} onChange={event => props.onLanguage(event.target.value)}>
          <option value="English">English</option><option value="Hindi">हिन्दी</option>
          <option value="Konkani">कोंकणी</option><option value="Tamil">தமிழ்</option>
        </select>
      </label>
      <label className="preference-row">Dark appearance <input type="checkbox" checked={props.isDark} onChange={props.onAppearance} /></label>
      <label className="preference-row">{props.dyslexicLabel} <input type="checkbox" checked={props.dyslexic} onChange={props.onDyslexic} /></label>
      <label className="preference-row">{props.highContrastLabel} <input type="checkbox" checked={props.highContrast} onChange={props.onHighContrast} /></label>
    </div>
  );
}

export function Dialog({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    dialog.current?.showModal();
  }, []);

  return (
    <dialog
      className="panel dialog"
      ref={dialog}
      aria-labelledby="dialog-title"
      onCancel={event => { event.preventDefault(); onClose(); }}
    >
      <div className="dialog-header">
        <h2 id="dialog-title">{title}</h2>
        <button type="button" className="icon-button" aria-label="Close dialog" onClick={onClose}><X size={20} /></button>
      </div>
      {children}
    </dialog>
  );
}
