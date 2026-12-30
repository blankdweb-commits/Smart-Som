// ResultShareModal — share a result "screenshot" (ResultShareCard PNG) to
// WhatsApp / Snapchat / Facebook / Instagram, copy it, or save it as an image.
//
// Props:
//   isOpen, onClose,
//   card:      ResultShareCard props object (badge/title/subtitle/...)
//   shareText: caption used for the native share sheet + web fallbacks
//   fileName:  downloaded PNG name, e.g. "polynurse-1v1-result.png"
//
// Platform honesty (see utils/shareResultImage.js): a browser page cannot
// attach a blob through a wa.me / sharer.php URL, and Snapchat/Instagram
// have no web share URL at all. So each platform button first tries the
// native file share (mobile sheet lists all four apps); otherwise it saves
// the PNG and opens the platform with the caption ready. The modal says so
// plainly instead of pretending the image travelled inside the link.
import React, { useCallback, useEffect, useRef, useState } from 'react';
import { Facebook, Ghost, Instagram } from 'lucide-react';
import Modal from './Modal';
import ResultShareCard from './ResultShareCard';
import { Check, Copy, Download, MessageCircle, Share2, X } from './Icons';
import {
  PLATFORM_SAVED_NOTE,
  PLATFORM_URLS,
  canShareImageFile,
  copyImageBlob,
  downloadImageBlob,
  openTabDuringGesture,
  renderResultCardToPngBlob,
  shareImageFileNatively,
} from '../utils/shareResultImage';

const PLATFORMS = [
  { id: 'whatsapp', label: 'WhatsApp', bg: '#25D366', fg: '#06381c', Icon: MessageCircle },
  { id: 'snapchat', label: 'Snapchat', bg: '#FFFC00', fg: '#3a3400', Icon: Ghost },
  { id: 'facebook', label: 'Facebook', bg: '#1877F2', fg: '#ffffff', Icon: Facebook },
  { id: 'instagram', label: 'Instagram', bg: '#E4405F', fg: '#ffffff', Icon: Instagram },
];

export default function ResultShareModal({ isOpen, onClose, card, shareText, fileName = 'polynurse-result.png' }) {
  const blobRef = useRef(null);
  const [busy, setBusy] = useState(null); // platform id | 'save' | 'copy' | 'native'
  const [status, setStatus] = useState(null); // { tone: 'ok'|'err'|'info', text }
  const [copied, setCopied] = useState(false);
  const [imageSize, setImageSize] = useState(null); // { width, height } once captured
  const [nativeAvailable] = useState(() => canShareImageFile());

  // Fresh modal => fresh capture/status (the result behind it has changed).
  useEffect(() => {
    if (isOpen) {
      blobRef.current = null;
      setBusy(null);
      setStatus(null);
      setCopied(false);
      setImageSize(null);
    }
  }, [isOpen]);

  const getBlob = useCallback(async () => {
    if (blobRef.current) return blobRef.current;
    // Painted from the same card data as the preview (Canvas 2D, 1080x1350)
    // — no DOM capture, so no html2canvas glyph clipping.
    const captured = await renderResultCardToPngBlob(card);
    blobRef.current = captured.blob;
    setImageSize({ width: captured.width, height: captured.height });
    return captured.blob;
  }, [card]);

  const runPlatform = useCallback(async (platform) => {
    setBusy(platform.id);
    setStatus(null);
    // Decide BEFORE capturing: with native file share we never open a tab;
    // without it the tab must be opened synchronously in this click gesture.
    const native = canShareImageFile();
    const goTab = native ? null : openTabDuringGesture();
    try {
      const blob = await getBlob();
      if (native) {
        const result = await shareImageFileNatively(blob, fileName, {
          title: 'My PolyNurse result',
          text: shareText,
        });
        if (result === 'shared') {
          setStatus({ tone: 'ok', text: `Shared! Pick ${platform.label} from the share sheet next time too — the image travels with it.` });
          return;
        }
        if (result === 'cancelled') {
          setStatus({ tone: 'info', text: 'Share cancelled — nothing was sent.' });
          return;
        }
        // Native share failed unexpectedly: fall through to save + open.
        downloadImageBlob(blob, fileName);
        window.open(PLATFORM_URLS[platform.id](shareText), '_blank', 'noopener,noreferrer');
        setStatus({ tone: 'info', text: PLATFORM_SAVED_NOTE[platform.id] });
        return;
      }
      downloadImageBlob(blob, fileName);
      const opened = goTab ? goTab(PLATFORM_URLS[platform.id](shareText)) : false;
      setStatus({
        tone: 'ok',
        text: PLATFORM_SAVED_NOTE[platform.id] + (opened ? '' : ' (new tab was blocked — open the app from your home screen and attach the saved image.)'),
      });
    } catch (err) {
      console.error('[ResultShareModal] platform share failed', platform.id, err);
      setStatus({ tone: 'err', text: `Could not create the result image. ${platform.label} was not opened.` });
    } finally {
      setBusy(null);
    }
  }, [fileName, getBlob, shareText]);

  const runNativeShare = useCallback(async () => {
    setBusy('native');
    setStatus(null);
    try {
      const blob = await getBlob();
      const result = await shareImageFileNatively(blob, fileName, {
        title: 'My PolyNurse result',
        text: shareText,
      });
      if (result === 'shared') setStatus({ tone: 'ok', text: 'Shared!' });
      else if (result === 'cancelled') setStatus({ tone: 'info', text: 'Share cancelled — nothing was sent.' });
      else setStatus({ tone: 'info', text: 'This browser cannot share images directly — use Save image below, then attach it in any app.' });
    } catch (err) {
      console.error('[ResultShareModal] native share failed', err);
      setStatus({ tone: 'err', text: 'Could not create the result image.' });
    } finally {
      setBusy(null);
    }
  }, [fileName, getBlob, shareText]);

  const runSave = useCallback(async () => {
    setBusy('save');
    setStatus(null);
    try {
      const blob = await getBlob();
      downloadImageBlob(blob, fileName);
      setStatus({ tone: 'ok', text: 'Image saved to your downloads.' });
    } catch (err) {
      console.error('[ResultShareModal] save failed', err);
      setStatus({ tone: 'err', text: 'Could not create the result image — nothing was saved.' });
    } finally {
      setBusy(null);
    }
  }, [fileName, getBlob]);

  const runCopy = useCallback(async () => {
    setBusy('copy');
    setStatus(null);
    try {
      const blob = await getBlob();
      const ok = await copyImageBlob(blob);
      if (ok) {
        setCopied(true);
        setTimeout(() => setCopied(false), 2200);
        setStatus({ tone: 'ok', text: 'Image copied — paste it into any chat or post.' });
      } else {
        setStatus({ tone: 'info', text: 'Copying images is not supported in this browser — use Save image instead.' });
      }
    } catch (err) {
      console.error('[ResultShareModal] copy failed', err);
      setStatus({ tone: 'err', text: 'Could not copy the image.' });
    } finally {
      setBusy(null);
    }
  }, [getBlob]);

  if (!isOpen) return null;

  return (
    <Modal isOpen={isOpen} onClose={onClose} label="Share result image" variant="bottom">
      <div data-testid="result-share-modal" className="p-5 sm:p-6">
        <div className="flex items-start justify-between gap-3 mb-4">
          <div>
            <h3 className="text-lg font-black text-slate-900 dark:text-white leading-tight">Share your result</h3>
            <p className="text-xs font-semibold text-slate-500 dark:text-slate-400 mt-0.5">
              A shareable image of your score card.
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close share dialog"
            className="p-2 rounded-xl bg-slate-100 dark:bg-white/10 text-slate-600 dark:text-slate-300 hover:opacity-80 shrink-0"
          >
            <X size={18} />
          </button>
        </div>

        <div className="mx-auto w-full max-w-[300px] rounded-[18px] shadow-2xl shadow-purple-900/30 overflow-hidden">
          <ResultShareCard card={card} />
        </div>

        {imageSize ? (
          <span data-testid="share-image-size" data-width={imageSize.width} data-height={imageSize.height} className="hidden" />
        ) : null}

        <div className="grid grid-cols-4 gap-2 mt-5">
          {PLATFORMS.map(({ id, label, bg, fg, Icon }) => (
            <button
              key={id}
              type="button"
              data-testid={`share-${id}`}
              data-share-platform={id}
              disabled={busy !== null}
              onClick={() => runPlatform({ id, label })}
              className="flex flex-col items-center gap-1.5 py-3 rounded-2xl font-black text-[11px] uppercase tracking-wide disabled:opacity-50 active:scale-95 transition-transform"
              style={{ background: bg, color: fg }}
            >
              {React.createElement(Icon, { size: 22 })}
              <span>{busy === id ? '…' : label}</span>
            </button>
          ))}
        </div>

        <div className="grid grid-cols-2 gap-2 mt-2">
          <button
            type="button"
            data-testid="share-save-image"
            disabled={busy !== null}
            onClick={runSave}
            className="flex items-center justify-center gap-2 py-3.5 rounded-2xl bg-slate-900 dark:bg-white text-white dark:text-slate-900 font-black text-xs uppercase tracking-widest disabled:opacity-50 active:scale-95 transition-transform"
          >
            <Download size={16} /> {busy === 'save' ? 'Saving…' : 'Save image'}
          </button>
          <button
            type="button"
            data-testid="share-copy-image"
            disabled={busy !== null}
            onClick={runCopy}
            className="flex items-center justify-center gap-2 py-3.5 rounded-2xl bg-slate-100 dark:bg-white/10 text-slate-800 dark:text-white font-black text-xs uppercase tracking-widest disabled:opacity-50 active:scale-95 transition-transform"
          >
            {copied ? <Check size={16} className="text-emerald-500" /> : <Copy size={16} />}
            {busy === 'copy' ? 'Copying…' : copied ? 'Copied!' : 'Copy image'}
          </button>
        </div>

        {nativeAvailable ? (
          <button
            type="button"
            data-testid="share-native"
            disabled={busy !== null}
            onClick={runNativeShare}
            className="mt-2 w-full flex items-center justify-center gap-2 py-3.5 rounded-2xl border-2 border-purple-200 dark:border-purple-500/40 text-purple-700 dark:text-purple-300 font-black text-xs uppercase tracking-widest disabled:opacity-50 active:scale-95 transition-transform"
          >
            <Share2 size={16} /> Share via installed apps…
          </button>
        ) : null}

        <p className="mt-3 text-[11px] leading-relaxed text-slate-500 dark:text-slate-400">
          {nativeAvailable
            ? 'The image is attached directly — WhatsApp, Snapchat, Facebook and Instagram all appear in your phone\u2019s share sheet.'
            : 'Websites cannot attach an image inside WhatsApp, Snapchat, Facebook or Instagram for you, so we save the image first and open the app with your caption ready — just attach the saved image.'}
        </p>

        {status ? (
          <div
            role="status"
            data-testid="share-status"
            data-tone={status.tone}
            className={`mt-3 p-3 rounded-xl text-xs font-bold leading-snug border ${
              status.tone === 'ok'
                ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-700 dark:text-emerald-300'
                : status.tone === 'err'
                  ? 'bg-red-500/10 border-red-500/30 text-red-600 dark:text-red-300'
                  : 'bg-slate-500/10 border-slate-400/30 text-slate-600 dark:text-slate-300'
            }`}
          >
            {status.text}
          </div>
        ) : null}
      </div>
    </Modal>
  );
}
