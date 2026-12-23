import { memo, useLayoutEffect, useRef, useSyncExternalStore } from "react";

const preference = matchMedia("(prefers-reduced-motion: reduce)");
function subscribe(update: () => void) {
  preference.addEventListener("change", update);
  return () => preference.removeEventListener("change", update);
}
export const useReducedMotion = () =>
  useSyncExternalStore(subscribe, () => preference.matches);

export function Count({ value }: { value: number }) {
  const el = useRef<HTMLElement>(null);
  const reduced = useReducedMotion();
  useLayoutEffect(() => {
    const node = el.current!;
    node.textContent = String(value);
    if (reduced || !Number.isSafeInteger(value) || value < 2) return;
    node.textContent = "0";
    const start = performance.now();
    let frame: number;
    function tick(now: number) {
      const t = Math.min(1, Math.max(0, now - start) / 570);
      node.textContent = String(Math.round(value * (1 - (1 - t) ** 3)));
      if (t < 1) frame = requestAnimationFrame(tick);
    }
    tick(start);
    return () => cancelAnimationFrame(frame);
  }, [value, reduced]);
  return (
    <strong ref={el} aria-label={String(value)}>
      {value}
    </strong>
  );
}

// Keep the geometry static. Only the two layers and a few nodes move.
export const Wave = memo(function Wave() {
  return (
    <svg className="wave" aria-hidden="true" viewBox="0 0 720 340" fill="none">
      {[0, 1].map((layer) => (
        <g key={layer} stroke={layer ? "#8de7ff" : "#24d7ce"}>
          {Array.from({ length: 24 }, (_, i) => {
            const n = layer * 24 + i;
            const d =
              "M -50 " +
              (87 + n * 4) +
              " C 210 " +
              (320 - n * 6) +
              " 314 " +
              (470 - n * 10) +
              " 480 " +
              (165 + n * 2) +
              " S 690 " +
              (10 + n * 7) +
              " 790 " +
              (74 + n * 2);
            return (
              <path
                key={n}
                d={d}
                opacity={n % 8 === 0 ? 0.72 : 0.31}
                strokeWidth={n % 8 === 0 ? 1.3 : 0.8}
                strokeDasharray={n % 3 === 1 ? "1 5" : undefined}
              />
            );
          })}
        </g>
      ))}
      <g stroke="#99e6ee" strokeOpacity=".4">
        <path d="M0 257 95 190 182 250 327 222 436 277 602 89 702 137 740 85 M95 190 135 289 182 250 248 303 327 222 406 174 436 277 550 220 602 89 674 35 702 137" />
        {[
          [95, 190],
          [182, 250],
          [327, 222],
          [436, 277],
          [602, 89],
          [702, 137],
          [135, 289],
          [248, 303],
          [406, 174],
          [550, 220],
          [674, 35],
        ].map(([x, y], i) => (
          <circle
            key={x}
            cx={x}
            cy={y}
            r={i % 3 === 0 ? 4 : 2.4}
            fill="#c0fffb"
            style={{ animationDelay: -i * 0.7 + "s" }}
          />
        ))}
      </g>
    </svg>
  );
});
