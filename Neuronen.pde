/**
 * NEURONEN
 * Ein Netz aus Nervenzellen wächst im Raum: Dendriten verzweigen sich, Axone
 * suchen andere Zellen und bilden Synapsen. Danach laufen Signale hindurch und
 * hinterlassen Lichtspuren. Gedacht vor allem als Druckgrafik.
 *
 * Modell: Dendriten wachsen durch Raumbesiedlung (space colonization), die
 * Signale folgen einem einfachen Feuermodell (Reize summieren, Schwelle, Ruhe).
 *
 * Processing 4, Java-Modus, keine Bibliotheken nötig.
 * Maus: ziehen dreht, Rad zoomt. Für A2 bei 360 dpi: Einstellungen >
 * maximalen Speicher auf 2048 MB setzen.
 */

import java.util.ArrayList;
import java.awt.image.*;
import java.io.File;
import java.io.PrintWriter;
import javax.imageio.*;
import javax.imageio.metadata.*;
import javax.imageio.stream.ImageOutputStream;
import processing.event.MouseEvent;

// ---------- Einstellungen ----------
float DRUCK_MM_B = 594;           // A2 quer
int   DRUCK_DPI  = 360;
long  startSeed  = 1906;          // Nobelpreis für Golgi und Cajal
int   WACHSTUM_BILDER = 420;

final int BILD_B = 1100, BILD_H = 778, PANEL = 260;
final float AUGE = 1150;          // Abstand der Kamera

Regler rZahl, rGroesse, rZweige, rVerb, rNach, rReiz, rDrehung, rNeigung, rZoom, rNebel, rUnscharf;
ArrayList<Regler> regler = new ArrayList<Regler>();
Regler aktiv = null;
ArrayList<Knopf> knoepfe = new ArrayList<Knopf>();

// ---------- Zustand ----------
long seed;
java.util.Random zuf = new java.util.Random();
ArrayList<Neuron> netz = new ArrayList<Neuron>();
ArrayList<Stueck> stuecke = new ArrayList<Stueck>();
ArrayList<Impuls> impulse = new ArrayList<Impuls>();
float wachstum = 0;               // 0..1
int takt = 0;                     // Schritte der Signalrechnung
float weite = 400;                // Ausdehnung des Netzes in der Tiefe
boolean pause = false, fahrt = false, signale = true, dornen = true, video = false, neuZeichnen = true;
int aufbau = 0, zelltyp = 3, palette = 0, videoBild = 0, ruhig = 0;
String[] AUFBAU = {"Wolke", "Hirnrinde", "Kugel", "Ring", "Helix", "Ebenen"};
String[] ZELLTYP = {"Pyramiden", "Sterne", "Purkinje", "gemischt"};
PGraphics bild;
PImage hintergrund;
String videoOrdner = "";
char auftrag = 0;
boolean auftragGezeigt = false;
String meldung = "";
int meldungBis = 0;

void settings() {
  size(BILD_B + PANEL, BILD_H);
  smooth(4);
}

void setup() {
  surface.setTitle("Neuronen");
  frameRate(30);
  textFont(createFont("SansSerif", 13));
  int y = 60, d = 32;
  rZahl     = neuerRegler("Zellen", 1, 140, 24, true, y);
  rGroesse  = neuerRegler("Größe der Zellen", 50, 260, 140, true, y += d);
  rZweige   = neuerRegler("Verzweigung", 0.2, 2.5, 1, false, y += d);
  rVerb     = neuerRegler("Verbindungen je Zelle", 0, 14, 5, true, y += d);
  rNach     = neuerRegler("Nachleuchten", 3, 150, 40, true, y += d);
  rReiz     = neuerRegler("Reiz", 0, 3, 1.4, false, y += d);
  rDrehung  = neuerRegler("Drehung", -180, 180, 20, true, y += d);
  rNeigung  = neuerRegler("Neigung", -90, 90, 8, true, y += d);
  rZoom     = neuerRegler("Zoom", 0.4, 5, 1.25, false, y += d);
  rNebel    = neuerRegler("Tiefennebel", 0, 1, 0.8, false, y += d);
  rUnscharf = neuerRegler("Tiefenunschärfe", 0, 1, 0.5, false, y += d);
  y += 25;
  String[] t = {"Überraschung: alles würfeln", "Neues Netz, gleiche Regler", "Neu wachsen lassen", "Anhalten: volle Qualität", "Aufbau", "Zelltyp", "Palette",
    "Signale", "Dornen", "Kamerafahrt", "PNG exportieren", "TIFF exportieren", "SVG exportieren", "Einzelbilder für Video"};
  char[] k = {'z', 'n', 'r', ' ', 'd', 'c', 'p', 's', 'o', 'k', '1', '2', '3', 'v'};
  for (int i = 0; i < t.length; i++) knoepfe.add(new Knopf(t[i], k[i], BILD_B + 18, y + i * 23));
  bild = createGraphics(BILD_B, BILD_H);
  seed = startSeed;
  neustart();
}

void neustart() {
  noiseSeed(seed);
  zuf = new java.util.Random(seed * 31 + 7);
  zuf.nextFloat();
  zufallsPalette();
  baueHintergrund();
  baueNetz();
  vonVorne();
}

void vonVorne() {
  zuf = new java.util.Random(seed * 17 + 3);
  wachstum = 0;
  takt = 0;
  impulse.clear();
  for (Neuron n : netz) {
    java.util.Arrays.fill(n.licht, 0);
    n.spannung = 0;
    n.feuert = -1;
    n.ruhe = 0;
  }
  neuZeichnen = true;
}

void draw() {
  if (auftrag != 0 && auftragGezeigt) {
    exportieren(auftrag);
    auftrag = 0;
  }
  boolean bewegt = false;
  if (!pause && auftrag == 0) {
    if (wachstum < 1) {
      wachstum = min(1, wachstum + 1.0 / WACHSTUM_BILDER);
      bewegt = true;
    } else if (signale) {
      signalSchritt();
      bewegt = true;
    }
    if (fahrt) {
      rDrehung.wert += 0.35;
      if (rDrehung.wert > 180) rDrehung.wert -= 360;
      bewegt = true;
    }
  }
  if (neuZeichnen) bewegt = true;
  // In Bewegung schnell, im Stillstand einmal in voller Qualität
  if (bewegt || ruhig < 6) {
    ruhig = bewegt ? 0 : ruhig + 1;
    if (bewegt || ruhig == 6) {
      bild.beginDraw();
      zeichneNetz(new Leinwand(bild), BILD_B, BILD_H, video || ruhig == 6, 1);
      bild.endDraw();
    }
  }
  neuZeichnen = false;
  image(bild, 0, 0);
  if (video) bild.save(videoOrdner + "/bild-" + nf(videoBild++, 5) + ".png");
  zeichnePanel();
  auftragGezeigt = auftrag != 0;
}

// =====================================================================
//  Nervenzelle: ein Baum aus Knoten, Knoten 0 ist der Zellkörper
// =====================================================================
class Neuron {
  int nr, typ, ebene = 0;
  float mx, my, mz, groesse, kern;        // Ort, Reichweite, Radius des Zellkörpers
  float[] oben = new float[3], quer = new float[3], tief = new float[3];
  float farbe, start;
  int n = 0, dendriten = 0;               // Knoten ab "dendriten" gehören zum Axon
  float[] x = new float[256], y = new float[256], z = new float[256], weg = new float[256], geburt = new float[256];
  int[] an = new int[256];
  float[] r, licht;
  int[] zielZelle, zielKnoten;            // Synapse am Ende eines Axonasts
  float maxWeg = 1;
  // Signal
  float spannung = 0, feuert = -1;        // feuert = zurückgelegter Weg des Impulses im Axon
  int ruhe = 0;
  // Projektion
  float[] px, py, pm, pt;

  int knoten(float a, float b, float c, int eltern, float g) {
    if (n == x.length) {
      x = expand(x);
      y = expand(y);
      z = expand(z);
      weg = expand(weg);
      geburt = expand(geburt);
      an = expand(an);
    }
    x[n] = a;
    y[n] = b;
    z[n] = c;
    an[n] = eltern;
    geburt[n] = g;
    weg[n] = eltern < 0 ? 0 : weg[eltern] + abst(a, b, c, x[eltern], y[eltern], z[eltern]);
    return n++;
  }

  // Ort aus dem eigenen Koordinatensystem (quer, oben, tief)
  float[] ort(float a, float b, float c) {
    return new float[]{mx + quer[0]*a + oben[0]*b + tief[0]*c, my + quer[1]*a + oben[1]*b + tief[1]*c, mz + quer[2]*a + oben[2]*b + tief[2]*c};
  }

  void baueDendriten() {
    float s = groesse, k = kern;
    knoten(mx, my, mz, -1, start);
    ArrayList<float[]> p = new ArrayList<float[]>();
    float v = rZweige.wert;
    ArrayList<float[]> st = new ArrayList<float[]>();       // Ansätze der Hauptäste
    if (typ == 1) {               // Sternzelle: nach allen Seiten
      for (int i = 0; i < 240 * v; i++) {
        float[] d = richtung();
        float q = s * pow(zf(0.02, 1), 0.45);
        p.add(ort(d[0] * q, d[1] * q, d[2] * q));
      }
      int zahl = 5 + zuf.nextInt(4);
      for (int i = 0; i < zahl; i++) st.add(richtung());
    } else if (typ == 0) {        // Pyramidenzelle: Spitzendendrit mit Krone, unten ein Rock
      for (int i = 0; i < 60 * v; i++) {
        float h = zf(0.35, 1.4) * s, w = zf(0, TWO_PI), q = zf(0.05, 0.4) * s;
        p.add(ort(cos(w) * q, h, sin(w) * q));
      }
      for (int i = 0; i < 130 * v; i++) {
        float h = zf(1.35, 1.95) * s, w = zf(0, TWO_PI), q = sqrt(zf(0, 1)) * 0.75 * s * (h / s - 0.95);
        p.add(ort(cos(w) * q, h, sin(w) * q));
      }
      for (int i = 0; i < 150 * v; i++) {
        float w = zf(0, TWO_PI), q = pow(zf(0.02, 1), 0.5) * 0.85 * s;
        p.add(ort(cos(w) * q, -zf(-0.1, 0.65) * q, sin(w) * q));
      }
      st.add(new float[]{0, 1, 0});
      int zahl = 4 + zuf.nextInt(3);
      for (int i = 0; i < zahl; i++) {
        float w = TWO_PI * (i + zf(-0.3, 0.3)) / zahl;
        st.add(new float[]{cos(w), -0.45, sin(w)});
      }
    } else {                      // Purkinjezelle: flacher, dichter Fächer
      for (int i = 0; i < 750 * v; i++) {
        float w = zf(0.06, 0.94) * PI, q = sqrt(zf(0.03, 1)) * 1.45 * s;
        p.add(ort(cos(w) * q * 1.05, sin(w) * q + 0.1 * s, zf(-0.05, 0.05) * s));
      }
      st.add(new float[]{zf(-0.35, 0.1), 1, 0});
      if (zuf.nextFloat() < 0.6) st.add(new float[]{zf(0.3, 0.7), 1, 0});
    }
    besiedle(p, st);
    dendriten = n;
    // Zickzack aus dem Wachstum glätten; Verzweigungen dürfen mitwandern
    float[][] c = {x, y, z};
    for (int runde = 0; runde < 3; runde++) {
      float[][] sum = new float[3][n];
      int[] kinder = new int[n];
      for (int i = 1; i < n; i++) {
        kinder[an[i]]++;
        for (int a = 0; a < 3; a++) sum[a][an[i]] += c[a][i];
      }
      for (int i = 1; i < n; i++) if (an[i] > 0 && kinder[i] > 0)
        for (int a = 0; a < 3; a++) c[a][i] = 0.5 * c[a][i] + 0.25 * c[a][an[i]] + 0.25 * sum[a][i] / kinder[i];
    }
  }

  // Raumbesiedlung: jeder freie Punkt zieht am nächstgelegenen Knoten
  void besiedle(ArrayList<float[]> punkte, ArrayList<float[]> ansaetze) {
    float schritt = constrain(groesse / 26, 2.6, 7), nah = schritt * 1.5;
    if (typ == 2) nah = schritt * 1.15;
    int m = punkte.size();
    int[] naechst = new int[m];
    float[] d = new float[m];
    java.util.Arrays.fill(d, 1e9);
    for (float[] a : ansaetze) {
      float l = sqrt(a[0]*a[0] + a[1]*a[1] + a[2]*a[2]);
      float[] q = ort(a[0] / l * kern * 1.15, a[1] / l * kern * 1.15, a[2] / l * kern * 1.15);
      knoten(q[0], q[1], q[2], 0, start + 0.03);
    }
    int neuAb = 1, runden = 110;
    byte[] kinder = new byte[60000];
    for (int runde = 0; runde < runden && n < 9000; runde++) {
      int bis = n;
      float[] ax = new float[bis], ay = new float[bis], az = new float[bis];
      boolean[] zieht = new boolean[bis];
      int offen = 0;
      for (int i = 0; i < m; i++) {
        if (d[i] < 0) continue;
        float[] q = punkte.get(i);
        for (int k = neuAb; k < bis; k++) {
          float e = abst(q[0], q[1], q[2], x[k], y[k], z[k]);
          if (e < d[i]) {
            d[i] = e;
            naechst[i] = k;
          }
        }
        if (d[i] < nah) {
          d[i] = -1;
          continue;
        }
        offen++;
        int k = naechst[i];
        ax[k] += (q[0] - x[k]) / d[i];
        ay[k] += (q[1] - y[k]) / d[i];
        az[k] += (q[2] - z[k]) / d[i];
        zieht[k] = true;
      }
      if (offen == 0) break;
      neuAb = bis;
      for (int k = 1; k < bis; k++) if (zieht[k] && kinder[k] < 3) {
        int e = an[k];
        float l = sqrt(ax[k]*ax[k] + ay[k]*ay[k] + az[k]*az[k]) + 1e-6;
        float vl = abst(x[k], y[k], z[k], x[e], y[e], z[e]) + 1e-6;
        float dx = ax[k] / l + 0.45 * (x[k] - x[e]) / vl + zf(-0.28, 0.28);
        float dy = ay[k] / l + 0.45 * (y[k] - y[e]) / vl + zf(-0.28, 0.28);
        float dz = az[k] / l + 0.45 * (z[k] - z[e]) / vl + zf(-0.28, 0.28);
        l = sqrt(dx*dx + dy*dy + dz*dz) + 1e-6;
        kinder[k]++;
        knoten(x[k] + dx / l * schritt, y[k] + dy / l * schritt, z[k] + dz / l * schritt, k, start + 0.03 + 0.42 * runde / runden);
      }
      if (n == bis) break;
    }
  }

  // Axon: zieht zu ausgewählten Dendriten anderer Zellen und verzweigt sich unterwegs
  void baueAxon() {
    float[] q = ort(0, -kern * 1.15, 0);
    int k = knoten(q[0], q[1], q[2], 0, 0);
    float schritt = 5, w = zf(0, 1000);
    for (int i = 1; i < groesse * 0.35 / schritt; i++) {
      float[] p = ort((noise(w + i * 0.1) - 0.5) * 30, -kern * 1.15 - i * schritt, (noise(w + 50 + i * 0.1) - 0.5) * 30);
      if (i == 1) {               // Versatz des Rauschens am Anfang herausnehmen
        q[0] = p[0] - x[k];
        q[1] = p[1] - y[k];
        q[2] = p[2] - z[k];
        float l = sqrt(q[0]*q[0] + q[1]*q[1] + q[2]*q[2]) + 1e-6, f = max(0, 1 - schritt / l);
        q[0] *= f;
        q[1] *= f;
        q[2] *= f;
      }
      k = knoten(p[0] - q[0], p[1] - q[1], p[2] - q[2], k, 0);
    }
    zielZelle = new int[0];
    zielKnoten = new int[0];
    IntList enden = new IntList(), zz = new IntList(), zk = new IntList();
    int zahl = min(netz.size() - 1, round(rVerb.wert * zf(0.5, 1.5)));
    boolean[] schon = new boolean[netz.size()];
    schon[nr] = true;
    for (int v = 0; v < zahl; v++) {
      // nahe Zellen bevorzugen
      float best = 1e9;
      Neuron ziel = null;
      for (int t = 0; t < 14; t++) {
        Neuron c = netz.get(zuf.nextInt(netz.size()));
        if (schon[c.nr] || (aufbau == 5 && c.ebene != ebene + 1)) continue;
        float e = abst(mx, my, mz, c.mx, c.my, c.mz) * zf(0.5, 1.5);
        if (e < best) {
          best = e;
          ziel = c;
        }
      }
      if (ziel == null || ziel.dendriten < 5) continue;
      schon[ziel.nr] = true;
      // Dendritenknoten und Abzweigung mit kurzem Weg suchen
      int ab = dendriten, auf = 1;
      best = 1e9;
      for (int t = 0; t < 16; t++) {
        int c = 1 + zuf.nextInt(ziel.dendriten - 1);
        int a = dendriten + zuf.nextInt(n - dendriten);
        for (int u = 0; u < 12; u++) {
          int b = dendriten + zuf.nextInt(n - dendriten);
          if (kosten(b, ziel, c) < kosten(a, ziel, c)) a = b;
        }
        float e = kosten(a, ziel, c);
        if (e < best) {
          best = e;
          ab = a;
          auf = c;
        }
      }
      int ende = zieheFaser(ab, ziel.x[auf], ziel.y[auf], ziel.z[auf], schritt);
      enden.append(ende);
      zz.append(ziel.nr);
      zk.append(auf);
    }
    zielZelle = new int[n];
    zielKnoten = new int[n];
    java.util.Arrays.fill(zielZelle, -1);
    for (int i = 0; i < enden.size(); i++) {
      zielZelle[enden.get(i)] = zz.get(i);
      zielKnoten[enden.get(i)] = zk.get(i);
    }
    for (int i = dendriten; i < n; i++) maxWeg = max(maxWeg, weg[i]);
    for (int i = dendriten; i < n; i++) geburt[i] = start + 0.2 + (0.97 - start - 0.2) * weg[i] / maxWeg;
  }

  float kosten(int a, Neuron t, int c) {
    return abst(x[a], y[a], z[a], t.x[c], t.y[c], t.z[c]) + 0.3 * weg[a];
  }

  int zieheFaser(int a, float qx, float qy, float qz, float schritt) {
    int e = max(0, an[a]);
    float l = abst(x[a], y[a], z[a], qx, qy, qz), vl = abst(x[a], y[a], z[a], x[e], y[e], z[e]) + 1e-6;
    float g = l * 0.4, x0 = x[a], y0 = y[a], z0 = z[a];
    float x1 = x0 + (x0 - x[e]) / vl * g, y1 = y0 + (y0 - y[e]) / vl * g, z1 = z0 + (z0 - z[e]) / vl * g;
    float x2 = lerp(x0, qx, 0.65) + zf(-0.18, 0.18) * l, y2 = lerp(y0, qy, 0.65) + zf(-0.18, 0.18) * l, z2 = lerp(z0, qz, 0.65) + zf(-0.18, 0.18) * l;
    int m = max(2, ceil(l * 1.12 / schritt)), k = a;
    float o = zf(0, 1000);
    for (int i = 1; i <= m; i++) {
      float t = i / float(m), u = 1 - t, zitter = min(30, l * 0.22) * sin(PI * t);
      float b0 = u*u*u, b1 = 3*u*u*t, b2 = 3*u*t*t, b3 = t*t*t;
      k = knoten(b0*x0 + b1*x1 + b2*x2 + b3*qx + (noise(o + i * 0.09) - 0.5) * zitter,
        b0*y0 + b1*y1 + b2*y2 + b3*qy + (noise(o + 200 + i * 0.09) - 0.5) * zitter,
        b0*z0 + b1*z1 + b2*z2 + b3*qz + (noise(o + 400 + i * 0.09) - 0.5) * zitter, k, 0);
    }
    return k;
  }

  // Dicken aus der Zahl der Enden, danach in kurze Stücke zerlegen
  void schliesseAb() {
    r = new float[n];
    licht = new float[n];
    px = new float[n];
    py = new float[n];
    pm = new float[n];
    pt = new float[n];
    int[] enden = new int[n], stark = new int[n];
    java.util.Arrays.fill(stark, -1);
    for (int i = n - 1; i > 0; i--) {
      if (enden[i] == 0) enden[i] = 1;
      enden[an[i]] += enden[i];
    }
    for (int i = 1; i < n; i++) if (an[i] > 0 && (stark[an[i]] < 0 || enden[i] > enden[stark[an[i]]])) stark[an[i]] = i;
    float fein = constrain(groesse / 125, 0.6, 1.6);
    for (int i = 1; i < n; i++) {
      boolean axon = i >= dendriten;
      r[i] = axon ? 0.62 * pow(enden[i], 0.2) : 0.42 * fein * pow(enden[i], typ == 2 ? 0.4 : 0.44);
      r[i] += kern * (axon ? 0.3 : 0.62) * exp(-max(0, weg[i] - kern * 0.7) / (kern * 0.75));
    }
    r[0] = kern * 0.7;
    for (int i = 1; i < n; i++) {
      if (an[i] > 0 && stark[an[i]] == i) continue;
      IntList l = new IntList();
      l.append(an[i]);
      int vor = -1;
      for (int k = i; k >= 0; k = stark[k]) {
        l.append(k);
        if (l.size() == 15 && stark[k] >= 0) {
          Stueck t = new Stueck(this, l.array());
          t.vor = vor;
          t.nach = stark[k];
          stuecke.add(t);
          vor = l.get(l.size() - 2);
          l = new IntList();
          l.append(k);
        }
      }
      if (l.size() > 1) {
        Stueck t = new Stueck(this, l.array());
        t.vor = vor;
        stuecke.add(t);
      }
    }
    stuecke.add(new Stueck(this, new int[]{0}));            // Kugel hinter den Astansätzen
    Stueck t = new Stueck(this, new int[]{0});              // und ihr weiches Licht davor
    t.vor = 0;
    stuecke.add(t);
  }

  int farbe() {
    int[] p = PAL[palette];
    return p[4 + int(farbe * (p.length - 4))];
  }
}

// Kurzes Aststück; ein einzelner Knoten steht für den Zellkörper
class Stueck {
  Neuron w;
  int[] k;
  int vor = -1, nach = -1;        // Nachbarknoten desselben Asts, -1 = hier beginnt oder endet er
  float tiefe;
  Stueck(Neuron w, int[] k) {
    this.w = w;
    this.k = k;
  }
}

float zf(float a, float b) {
  return a + zuf.nextFloat() * (b - a);
}

float abst(float a, float b, float c, float d, float e, float f) {
  return sqrt((a-d)*(a-d) + (b-e)*(b-e) + (c-f)*(c-f));
}

float[] richtung() {
  float c = zf(-1, 1), w = zf(0, TWO_PI), s = sqrt(1 - c * c);
  return new float[]{cos(w) * s, c, sin(w) * s};
}

// =====================================================================
//  Aufbau des Netzes
// =====================================================================
void baueNetz() {
  netz.clear();
  stuecke.clear();
  int zahl = int(rZahl.wert);
  float drall = zf(0, TWO_PI);
  for (int i = 0; i < zahl; i++) {
    Neuron n = new Neuron();
    n.nr = i;
    n.typ = zelltyp < 3 ? zelltyp : zuf.nextFloat() < 0.5 ? 0 : zuf.nextFloat() < 0.75 ? 1 : 2;
    n.farbe = zuf.nextFloat();
    n.start = zf(0, 0.22);
    n.groesse = rGroesse.wert * exp((float)zuf.nextGaussian() * 0.28);
    n.kern = constrain(3.2 + n.groesse * 0.035, 4, 12) * (n.typ == 2 ? 1.2 : 1);
    float bx = 0, by = 0, bz = 0;
    float[] o = {zf(-0.25, 0.25), -1, zf(-0.25, 0.25)};     // "oben" ist im Bild oben
    // Mehrere Orte probieren und den mit dem größten Abstand nehmen
    float best = -1;
    for (int t = 0; t < 12; t++) {
      float ax = 0, ay = 0, az = 0;
      float[] ao = o;
      int ebene = 0;
      if (aufbau == 0) {
        float[] d = richtung();
        float q = pow(zuf.nextFloat(), 0.4);
        ax = d[0] * q * 430;
        ay = d[1] * q * 270;
        az = d[2] * q * 330;
        ao = richtung();
      } else if (aufbau == 1) {
        ebene = zuf.nextInt(3);
        ax = zf(-520, 520);
        az = zf(-330, 330);
        ay = -60 + ebene * 150 + zf(-35, 35) + 40 * sin(ax * 0.006 + drall);
        ao = new float[]{zf(-0.1, 0.1), -1, zf(-0.1, 0.1)};
      } else if (aufbau == 2) {
        float[] d = richtung();
        ax = d[0] * 225;
        ay = d[1] * 225;
        az = d[2] * 225;
        ao = d;
      } else if (aufbau == 3) {
        float w = zf(0, TWO_PI);
        ax = cos(w) * 300 + zf(-30, 30);
        az = sin(w) * 300 + zf(-30, 30);
        ay = zf(-40, 40);
        ao = new float[]{cos(w) * 0.8, zf(-1, 1), sin(w) * 0.8};
      } else if (aufbau == 4) {
        float h = (i + zf(0, 1)) / zahl, w = h * TWO_PI * 1.6 + drall + (i % 2) * PI;
        ax = (h - 0.5) * 980;
        ay = cos(w) * 150;
        az = sin(w) * 150;
        ao = new float[]{zf(-0.3, 0.3), cos(w), sin(w)};
      } else {
        ebene = i % 5;
        ax = (ebene - 2) * 210 + zf(-14, 14);
        ay = zf(-240, 240);
        az = zf(-240, 240);
        ao = new float[]{-1, zf(-0.2, 0.2), zf(-0.2, 0.2)};
      }
      float nah = 1e9;
      for (Neuron m : netz) nah = min(nah, abst(ax, ay, az, m.mx, m.my, m.mz));
      if (nah > best) {
        best = nah;
        bx = ax;
        by = ay;
        bz = az;
        o = ao;
        n.ebene = ebene;
      }
      if (aufbau == 0 || aufbau == 2) o = ao;
    }
    n.mx = bx;
    n.my = by;
    n.mz = bz;
    if (aufbau == 2 || aufbau == 4) {                       // nach außen gerichtet
      o = aufbau == 2 ? new float[]{bx, by, bz} : new float[]{zf(-40, 40), by, bz};
    }
    achsen(n, o, zf(0, TWO_PI));
    netz.add(n);
  }
  for (Neuron n : netz) n.baueDendriten();
  for (Neuron n : netz) n.baueAxon();
  weite = 200;
  for (Neuron n : netz) {
    n.schliesseAb();
    weite = max(weite, mag(n.mx, n.mz) * 0.95);
  }
}

// Rechtwinkliges System mit o als Hochachse, um w verdreht
void achsen(Neuron n, float[] o, float w) {
  float l = sqrt(o[0]*o[0] + o[1]*o[1] + o[2]*o[2]) + 1e-6;
  float a = o[0] / l, b = o[1] / l, c = o[2] / l;
  float hx = abs(a) < 0.8 ? 1 : 0, hy = 1 - hx;
  float ux = -hy * c, uy = hx * c, uz = hy * a - hx * b;    // o x h, h liegt in der Ebene
  float m = sqrt(ux*ux + uy*uy + uz*uz) + 1e-6;
  ux /= m;
  uy /= m;
  uz /= m;
  float vx = b * uz - c * uy, vy = c * ux - a * uz, vz = a * uy - b * ux;
  float co = cos(w), si = sin(w);
  n.oben = new float[]{a, b, c};
  n.quer = new float[]{ux * co + vx * si, uy * co + vy * si, uz * co + vz * si};
  n.tief = new float[]{vx * co - ux * si, vy * co - uy * si, vz * co - uz * si};
}

// =====================================================================
//  Signale
// =====================================================================
class Impuls {                    // läuft im Dendriten von der Synapse zum Zellkörper
  Neuron w;
  int k;
  float rest = 0;
  Impuls(Neuron w, int k) {
    this.w = w;
    this.k = k;
  }
}

void signalSchritt() {
  takt++;
  float aus = exp(-1 / rNach.wert);
  for (Neuron n : netz) {
    for (int i = 0; i < n.n; i++) n.licht[i] *= aus;
    n.spannung *= 0.985;
    if (n.ruhe > 0) n.ruhe--;
    if (n.feuert < 0 && n.ruhe == 0 && (n.spannung > 1 || zuf.nextFloat() < 0.0035 * rReiz.wert)) {
      n.feuert = 0;
      n.spannung = 0;
      n.licht[0] = 1;
    }
    if (n.feuert >= 0) {
      float von = n.feuert, bis = von + 7;
      for (int i = n.dendriten; i < n.n; i++) if (n.weg[i] > von && n.weg[i] <= bis) {
        n.licht[i] = 1;
        if (n.zielZelle[i] >= 0) impulse.add(new Impuls(netz.get(n.zielZelle[i]), n.zielKnoten[i]));
      }
      n.feuert = bis;
      if (bis > n.maxWeg) {
        n.feuert = -1;
        n.ruhe = 25;
      }
    }
  }
  for (int i = impulse.size() - 1; i >= 0; i--) {
    Impuls p = impulse.get(i);
    p.rest += 5;
    while (p.k > 0) {
      int e = p.w.an[p.k];
      float l = p.w.weg[p.k] - p.w.weg[e];
      if (p.rest < l) break;
      p.rest -= l;
      p.w.licht[p.k] = 1;
      p.k = e;
    }
    if (p.k == 0) {
      p.w.spannung += 0.55;
      p.w.licht[0] = max(p.w.licht[0], 0.6);
      impulse.remove(i);
    }
  }
}

// =====================================================================
//  Zeichnen
// =====================================================================
//   Mitte und Rand des Hintergrunds, Signal heiß und warm, dann die Zellen
int[][] PAL = {
  {0xff111B33, 0xff04060D, 0xffFFF6D8, 0xffFFA02E, 0xff4F7FB8, 0xff5D93A8, 0xff6A73B5, 0xff4A9AA0, 0xff7C8FC4},                          // Fluoreszenz
  {0xffF4EAD3, 0xffE2D2B0, 0xffE0301E, 0xffD9822B, 0xff2B211B, 0xff3A2C22, 0xff4B382A, 0xff241D1C},                                      // Cajal
  {0xffE9A93F, 0xffB8661B, 0xffF6FBFF, 0xff1F6E8C, 0xff1E120C, 0xff2D1A10, 0xff3A2010},                                                  // Golgi
  {0xff15131F, 0xff060509, 0xffFFFFFF, 0xffFFE27A, 0xffE4576B, 0xff4FB6A8, 0xffF0A048, 0xff6C7BE0, 0xffB867C6, 0xff9CC257, 0xff4AA3DF}, // Regenbogen
  {0xffF7F8F7, 0xffDDE3E4, 0xffE8482C, 0xffF2A541, 0xff33616F, 0xff4F8791, 0xff7A6F92, 0xff2F4858, 0xff8FA9A3},                          // Porzellan
  {0xff2A0F1E, 0xff0D0409, 0xffFFF2E0, 0xffFF5B3A, 0xffB8506A, 0xff8E4A78, 0xffC97A62, 0xff70456F},                                      // Glut
  null                                                                                                                                  // Zufall
};
String[] PAL_NAME = {"Fluoreszenz", "Cajal", "Golgi", "Regenbogen", "Porzellan", "Glut", "Zufall"};

void zufallsPalette() {
  java.util.Random q = new java.util.Random(seed * 7919 + 17);
  q.nextFloat();
  boolean dunkel = q.nextFloat() < 0.6;
  float ton = q.nextFloat(), breit = 0.05 + 0.25 * q.nextFloat(), sig = ton + 0.5 + 0.16 * (q.nextFloat() - 0.5), th = q.nextFloat() < 0.6 ? ton : sig;
  int[] p = new int[9];
  p[0] = dunkel ? hsb(th, 0.6, 0.18) : hsb(th, 0.06, 0.96);
  p[1] = dunkel ? hsb(th + 0.03, 0.65, 0.045) : hsb(th + 0.02, 0.13, 0.86);
  p[2] = dunkel ? hsb(sig, 0.12, 1) : hsb(sig, 0.88, 0.85);
  p[3] = dunkel ? hsb(sig + 0.03, 0.75, 1) : hsb(sig + 0.05, 0.75, 0.93);
  for (int i = 0; i < 5; i++) {
    float h = ton + (q.nextFloat() - 0.5) * 2 * breit;
    p[4 + i] = dunkel ? hsb(h, 0.35 + 0.3 * q.nextFloat(), 0.6 + 0.2 * q.nextFloat()) : hsb(h, 0.3 + 0.45 * q.nextFloat(), 0.2 + 0.35 * q.nextFloat());
  }
  PAL[PAL.length - 1] = p;
}

int hsb(float h, float s, float b) {
  return java.awt.Color.HSBtoRGB(h - floor(h), s, b);
}

float hell(int c) {
  return (0.3 * ((c >> 16) & 255) + 0.59 * ((c >> 8) & 255) + 0.11 * (c & 255)) / 255;
}

int alpha(int c, float a) {
  return (int(constrain(a, 0, 1) * 255) << 24) | (c & 0xffffff);
}

void baueHintergrund() {
  int b = 1000, h = 707;
  hintergrund = createImage(b, h, RGB);
  hintergrund.loadPixels();
  int[] p = PAL[palette];
  java.util.Random q = new java.util.Random(seed);
  boolean papier = hell(p[0]) > 0.45;
  for (int j = 0; j < h; j++) for (int i = 0; i < b; i++) {
    float t = mag((i - b * 0.5) / (b * 0.62), (j - h * 0.46) / (h * 0.66));
    float wolke = (noise(300 + i * 0.005, 300 + j * 0.005) - 0.5) * 0.7;
    t = constrain(t * t * 0.85 + wolke, 0, 1);
    float korn = (float)q.nextGaussian() * (papier ? 2.2 : 0.9);
    int c0 = p[0], c1 = p[1], c = 0xff;
    for (int s = 16; s >= 0; s -= 8) c = (c << 8) | int(constrain(lerp((c0 >> s) & 255, (c1 >> s) & 255, t) + korn + 0.5, 0, 255));
    hintergrund.pixels[j * b + i] = c;
  }
  hintergrund.updatePixels();
}

float bildB, bildH;
int grundTon;
boolean dunklerGrund;

void projiziere() {
  float a = radians(rDrehung.wert), b = radians(rNeigung.wert);
  float ca = cos(a), sa = sin(a), cb = cos(b), sb = sin(b), f = rZoom.wert * bildB / 1000;
  for (Neuron n : netz) for (int i = 0; i < n.n; i++) {
    float x = n.x[i] * ca + n.z[i] * sa, z = n.z[i] * ca - n.x[i] * sa;
    float y = n.y[i] * cb - z * sb;
    z = n.y[i] * sb + z * cb;     // größer = weiter weg
    float p = AUGE / max(120, AUGE + z) * f;
    n.px[i] = bildB / 2 + x * p;
    n.py[i] = bildH / 2 + y * p;
    n.pm[i] = p;
    n.pt[i] = z;
  }
}

int nebel(int c, float t) {
  float u = constrain((t + weite) / (2 * weite), 0, 1);
  return lerpColor(c, grundTon, rNebel.wert * 0.9 * u);
}

float reife(Neuron n, int k) {    // Äste werden nach der Geburt noch dicker
  return constrain((wachstum - n.geburt[k]) / 0.18, 0, 1);
}

// voll = geglättete Kurven, Glanzlicht, Dornen, Unschärfe; feiner = Auflösung der unscharfen Ebenen
void zeichneNetz(Ziel z, float b, float h, boolean voll, int feiner) {
  bildB = b;
  bildH = h;
  int[] p = PAL[palette];
  grundTon = lerpColor(p[0], p[1], 0.4);
  dunklerGrund = hell(p[0]) < 0.45;
  projiziere();
  z.bild(hintergrund, 0, 0, b, h);
  ArrayList<Stueck> da = new ArrayList<Stueck>();
  for (Stueck s : stuecke) {
    Neuron w = s.w;
    if (w.geburt[s.k[min(1, s.k.length - 1)]] > wachstum) continue;
    float t = 0, x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
    for (int k : s.k) {
      t += w.pt[k] / s.k.length;
      x0 = min(x0, w.px[k]);
      x1 = max(x1, w.px[k]);
      y0 = min(y0, w.py[k]);
      y1 = max(y1, w.py[k]);
    }
    float rand = 20 * w.pm[s.k[0]];
    if (x1 < -rand || x0 > b + rand || y1 < -rand || y0 > h + rand || t < 180 - AUGE) continue;
    s.tiefe = t + (s.k.length > 1 ? 0 : s.vor < 0 ? w.kern * 0.3 : -w.kern * 1.6);
    da.add(s);
  }
  java.util.Collections.sort(da, new java.util.Comparator<Stueck>() {
    public int compare(Stueck a, Stueck c) {
      return Float.compare(c.tiefe, a.tiefe);
    }
  });
  int i = 0;
  if (voll && rUnscharf.wert > 0) {                         // zwei unscharfe Ebenen hinten
    float[] grenze = {weite * 0.55, weite * 0.15};
    float[] radius = {5.5 * rUnscharf.wert, 2.2 * rUnscharf.wert};
    int eb = 1100 * feiner, eh = round(eb * h / b);
    for (int e = 0; e < 2; e++) {
      int von = i;
      while (i < da.size() && da.get(i).tiefe > grenze[e]) i++;
      if (i == von) continue;
      PGraphics pg = createGraphics(eb, eh);
      pg.beginDraw();
      pg.scale(eb / b);
      Leinwand l = new Leinwand(pg);
      for (int k = von; k < i; k++) zeichneStueck(l, da.get(k), voll);
      pg.endDraw();
      z.bild(verwische(pg, radius[e] * feiner), 0, 0, b, h);
    }
  }
  for (; i < da.size(); i++) zeichneStueck(z, da.get(i), voll);
  PImage g = leuchten(voll);
  if (g != null) z.bild(g, 0, 0, b, h);
}

PImage verwische(PGraphics pg, float radius) {
  int r = round(radius), b = pg.width, h = pg.height;
  pg.loadPixels();
  PImage p = createImage(b, h, ARGB);
  p.loadPixels();
  if (r < 1) arrayCopy(pg.pixels, p.pixels);
  else {
    float[][] f = new float[4][b * h];                      // mit Deckkraft vormultipliziert
    for (int i = 0; i < b * h; i++) {
      int c = pg.pixels[i];
      float a = (c >>> 24) / 255.0;
      f[3][i] = a;
      for (int k = 0; k < 3; k++) f[k][i] = ((c >> (16 - 8 * k)) & 255) * a;
    }
    for (int k = 0; k < 4; k++) for (int m = 0; m < 2; m++) weich(f[k], b, h, r);
    for (int i = 0; i < b * h; i++) {
      float a = f[3][i];
      if (a < 0.002) continue;
      p.pixels[i] = alpha((int(constrain(f[0][i] / a, 0, 255)) << 16) | (int(constrain(f[1][i] / a, 0, 255)) << 8) | int(constrain(f[2][i] / a, 0, 255)), a);
    }
  }
  p.updatePixels();
  return p;
}

final int MP = 170;               // Punkte je Stück nach dem Glätten
float[] bx = new float[MP], by = new float[MP], br = new float[MP], bl = new float[MP], saum = new float[MP];
float[] ux = new float[2 * MP], uy = new float[2 * MP];
float rund = 0;                   // über so viele Punkte schwillt ein Band am Anfang rund an
int feinheit = 3;                 // Zwischenpunkte je Knoten in voller Qualität

void zeichneStueck(Ziel z, Stueck s, boolean voll) {
  Neuron w = s.w;
  if (s.k.length == 1) {
    zeichneKern(z, w, voll, s.vor >= 0);
    return;
  }
  boolean axon = s.k[1] >= w.dendriten;
  int m = 0;                      // so weit ist das Stück schon gewachsen
  while (m < s.k.length && w.geburt[s.k[m]] <= wachstum) m++;
  if (m < 2) return;
  float punkt = bildB / 1100;     // ein Bildschirmpunkt, für Mindestdicken
  float mitte = w.pm[s.k[m / 2]];
  boolean anfang = s.vor < 0, ende = m < s.k.length || s.nach < 0;
  int fein = voll ? feinheit : 1, n = 0, e = s.k[m - 1];
  float rEltern = w.r[s.k[0]] * reife(w, s.k[0]) * w.pm[s.k[0]];
  for (int i = 0; i < m - 1; i++) {
    int b = s.k[i], c = s.k[i + 1];
    int a = i > 0 ? s.k[i - 1] : anfang ? b : s.vor, d = i + 2 < m ? s.k[i + 2] : ende ? c : s.nach;
    // Abzweigung: beginnt so breit wie der Ast selbst, mit einer kleinen Kehle
    float rb = i == 0 && anfang && b > 0 ? min(w.r[b], w.r[c] * 1.3) : w.r[b];
    rb *= reife(w, b) * w.pm[b];
    float rc = w.r[c] * reife(w, c) * w.pm[c];
    for (int t = 0; t < fein; t++) {
      float u = t / float(fein);
      bx[n] = curvePoint(w.px[a], w.px[b], w.px[c], w.px[d], u);
      by[n] = curvePoint(w.py[a], w.py[b], w.py[c], w.py[d], u);
      br[n] = lerp(rb, rc, u);
      bl[n++] = lerp(glut(w, b), glut(w, c), u);
    }
  }
  bx[n] = w.px[e];
  by[n] = w.py[e];
  br[n] = w.r[e] * reife(w, e) * w.pm[e];
  bl[n++] = glut(w, e);
  int spitze = n - 1;
  if (!ende) {                    // hauchdünn überlappen, sonst blitzt eine Naht durch
    float dx = bx[n-1] - bx[n-2], dy = by[n-1] - by[n-2], l = sqrt(dx*dx + dy*dy) + 1e-6;
    bx[n-1] += dx / l * 0.35 * punkt;
    by[n-1] += dy / l * 0.35 * punkt;
  }
  if (ende && voll) {             // runde Astspitze
    float dx = bx[n-1] - bx[n-2], dy = by[n-1] - by[n-2], l = sqrt(dx*dx + dy*dy) + 1e-6, q = br[n-1];
    for (int i = 1; i <= 5; i++) {
      float u = i / 5.0 * HALF_PI;
      bx[n] = bx[spitze] + dx / l * q * sin(u);
      by[n] = by[spitze] + dy / l * q * sin(u);
      br[n] = q * cos(u);
      bl[n++] = bl[spitze];
    }
  }
  int farbe = nebel(axon ? lerpColor(w.farbe(), grundTon, 0.18) : w.farbe(), s.tiefe);
  float dick = 0;
  for (int i = 0; i < n; i++) dick = max(dick, br[i]);

  int raus = 0, stufen = voll ? constrain(round(dick / 0.9), 2, maxStufen) : 2;
  if (!voll && dick < 1.3 * punkt) band(z, 0, n, 1, 0.3 * punkt, 0, farbe);    // in Bewegung vereinfachen
  else {
    // Ab hier tritt der Ast aus seinem Elternast heraus
    if (anfang) while (raus < n - 3 && dist(bx[raus], by[raus], bx[0], by[0]) < rEltern * 0.85) raus++;
    // Weicher Saum in Grundfarbe trennt vordere von hinteren Ästen
    int aus = max(2, fein);
    if (n - raus > 3) {
      for (int i = raus; i < n; i++) {
        float u = anfang ? constrain((i - raus) / (2.0 * aus), 0, 1) : 1, v = ende ? constrain((n - 1 - i) / (2.0 * aus), 0, 1) : 1;
        saum[i] = u * v * (0.55 * mitte + 0.4 * punkt + 0.12 * br[i]);
      }
      int grau = nebel(grundTon, s.tiefe);
      int lagen = !voll ? 1 : maxStufen > 6 ? 8 : 3;
      rund = anfang ? raus * 0.6 + 1 : 0;                   // am Ansatz nichts vom Zellkörper verdecken
      for (int i = 0; i < lagen; i++) band(z, raus, n, 1, (lagen - i) / float(lagen) * 1.5, 0, alpha(grau, 1 - pow(0.25, 1.0 / lagen)), true);
      rund = 0;
    }
    if (voll && dornen && !axon) zeichneDornen(z, s, m, rundung(farbe, 0), farbe, punkt);
    // Rundung aus ineinanderliegenden Bändern, je dicker, desto feiner abgestuft
    for (int i = 0; i < stufen; i++) {
      float t = i / float(stufen - 1);
      if (stufen == 2) t *= 0.45;
      int von = anfang ? int(raus * (1 - 0.75 * min(1, t * 2.2))) : 0;
      rund = anfang ? raus * 0.6 + 1 : 0;
      if (n - von > 1) band(z, von, n, 1 - 0.86 * t, i == 0 ? 0.2 * punkt : 0, 0.55 * t, rundung(farbe, t));
      rund = 0;
    }
  }

  // Signal: heiß an der Front, dahinter abkühlend. Gleiche Rundung wie der Ast,
  // damit es nahtlos in dessen Farbe ausläuft
  float meist = 0;
  for (int i = 0; i <= spitze; i++) meist = max(meist, bl[i]);
  if (meist > 0.03 && (!voll || dick < 1.25 * punkt)) {
    for (int i = 0; i < spitze; i++) {
      float l = (bl[i] + bl[i + 1]) / 2;
      if (l > 0.03) z.linie(bx[i], by[i], bx[i+1], by[i+1], max(0.9 * punkt, (br[i] + br[i+1]) * (0.8 + 0.25 * l)), signalTon(farbe, l, s.tiefe));
    }
  } else if (meist > 0.01) {
    for (int j = 0; j < stufen; j++) {
      float t = j / float(stufen - 1);
      if (stufen == 2) t *= 0.45;
      int von = anfang ? int(raus * (1 - 0.75 * min(1, t * 2.2))) : 0;
      rund = anfang ? raus * 0.6 + 1 : 0;
      for (int i = von; i < spitze; i++) scheibe(z, i, von, spitze, t, rundung(signalTon(farbe, (bl[i] + bl[i + 1]) / 2, s.tiefe), t));
      rund = 0;
    }
  }
  // Endknopf an der Synapse
  if (axon && w.zielZelle[e] >= 0) {
    float l = w.licht[e];
    int f = l > 0.03 ? nebel2(signalFarbe(farbe, l), s.tiefe) : farbe;
    kugel(z, bx[spitze], by[spitze], 2.2 * w.pm[e] * reife(w, e), f, voll);
  }
}

int maxStufen = 6;

int signalTon(int farbe, float l, float tiefe) {
  return nebel2(signalFarbe(farbe, l), lerp(tiefe, -weite, 1 - min(1, l * 4)));
}

// Ein Querschnitt des Asts zwischen zwei Punkten, bündig mit den Bändern darunter
float[] sx = new float[4], sy = new float[4];

void scheibe(Ziel z, int i, int von, int bis, float t, int farbe) {
  for (int e = 0; e < 2; e++) {
    int k = i + e, a = max(von, k - 1), b = min(bis, k + 1);
    float dx = bx[b] - bx[a], dy = by[b] - by[a], l = sqrt(dx * dx + dy * dy) + 1e-6, r = br[k] * (1 - 0.86 * t);
    dx /= l;
    dy /= l;
    if (k - von < rund) r *= sqrt(1 - sq(1 - (k - von) / rund));
    float ox = -0.33 * t * br[k] + dx * (e * 2 - 1) * 0.4, oy = -0.44 * t * br[k] + dy * (e * 2 - 1) * 0.4;
    sx[e * 3] = bx[k] - dy * r + ox;                        // Reihenfolge 0, 1, 2, 3 im Umlauf
    sy[e * 3] = by[k] + dx * r + oy;
    sx[1 + e] = bx[k] + dy * r + ox;
    sy[1 + e] = by[k] - dx * r + oy;
  }
  z.flaeche(sx, sy, 4, farbe);
}

// Farbe eines runden Asts vom Rand (0) bis zum Glanzlicht (1)
int rundung(int f, float t) {
  if (t < 0.45) return lerpColor(dunklerGrund ? lerpColor(f, grundTon, 0.6) : lerpColor(f, 0xff000000, 0.3), f, t / 0.45);
  int hoch = lerpColor(f, dunklerGrund ? 0xffFFFFFF : lerpColor(p0(), 0xffFFFFFF, 0.4), dunklerGrund ? 0.45 : 0.35);
  return lerpColor(f, hoch, (t - 0.45) / 0.55);
}

void kugel(Ziel z, float x, float y, float r, int f, boolean voll) {
  int dunkel = dunklerGrund ? lerpColor(f, grundTon, 0.6) : lerpColor(f, 0xff000000, 0.35), hoch = lerpColor(f, 0xffFFFFFF, 0.6);
  int stufen = voll ? constrain(round(r / 0.8), 3, 40) : 3;
  for (int i = 0; i < stufen; i++) {                        // aus versetzten Kreisen
    float t = i / float(stufen - 1), q = r * (1 - 0.9 * t);
    int c = t < 0.45 ? lerpColor(dunkel, f, t / 0.45) : lerpColor(f, hoch, (t - 0.45) / 0.55);
    z.kreis(x - 0.3 * (r - q), y - 0.4 * (r - q), 2 * q, c);
  }
}

// Helligkeit eines Knotens; der Zellkörper strahlt in seine Astansätze hinein
float glut(Neuron w, int k) {
  float q = w.weg[k] / w.kern;
  return q > 4 ? w.licht[k] : max(w.licht[k], w.licht[0] * exp(-0.4 * q * q));
}

int p0() {
  return PAL[palette][0];
}

int signalFarbe(int farbe, float l) {
  int[] p = PAL[palette];
  return l > 0.55 ? lerpColor(p[3], p[2], (l - 0.55) / 0.45) : lerpColor(farbe, p[3], l / 0.55);
}

int nebel2(int c, float t) {      // Signale durchdringen den Nebel besser
  float u = constrain((t + weite) / (2 * weite), 0, 1);
  return lerpColor(c, grundTon, rNebel.wert * 0.55 * u);
}

// Band mit veränderlicher Breite entlang bx/by; schiebt sich um "licht" zum Licht hin
void band(Ziel z, int von, int bis, float mal, float plus, float licht, int farbe) {
  band(z, von, bis, mal, plus, licht, farbe, false);
}

// mitSaum: "plus" vervielfacht dann die vorbereitete Saumbreite
void band(Ziel z, int von, int bis, float mal, float plus, float licht, int farbe, boolean mitSaum) {
  int n = bis - von;
  for (int i = von; i < bis; i++) {
    int a = max(von, i - 1), b = min(bis - 1, i + 1);
    float dx = bx[b] - bx[a], dy = by[b] - by[a], l = sqrt(dx * dx + dy * dy) + 1e-6, r = br[i] * mal + plus * (mitSaum ? saum[i] : 1);
    if (i - von < rund) r *= sqrt(1 - sq(1 - (i - von) / rund));
    float ox = -0.6 * br[i] * licht, oy = -0.8 * br[i] * licht;
    ux[i - von] = bx[i] - dy / l * r + ox;
    uy[i - von] = by[i] + dx / l * r + oy;
    ux[2 * n - 1 - i + von] = bx[i] + dy / l * r + ox;
    uy[2 * n - 1 - i + von] = by[i] - dx / l * r + oy;
  }
  z.flaeche(ux, uy, 2 * n, farbe);
}

void zeichneDornen(Ziel z, Stueck s, int m, int dunkel, int farbe, float punkt) {
  Neuron w = s.w;
  for (int i = 1; i < m; i++) {
    int k = s.k[i], v = s.k[i - 1];
    if (w.weg[k] < w.kern * 3 || w.r[k] > 3 || reife(w, k) < 0.6) continue;
    float lauf = atan2(w.py[k] - w.py[v], w.px[k] - w.px[v]);
    for (int j = 0; j < 3; j++) {
      float q = sin(k * 12.9898 + j * 78.233 + w.nr * 3.1) * 43758.5;
      q -= floor(q);
      float q2 = (q * 61.7) % 1, q3 = (q * 233.3) % 1;
      if (q3 > 0.6) continue;
      float a = lauf + (q2 < 0.5 ? 1 : -1) * (HALF_PI + (q - 0.5) * 1.3), l = (w.r[k] + 0.5 + 1.3 * q * q) * w.pm[k];
      float tx = lerp(w.px[v], w.px[k], q2), ty = lerp(w.py[v], w.py[k], q2);
      float ex = tx + cos(a) * l, ey = ty + sin(a) * l, kopf = (0.42 + 0.42 * q2) * w.pm[k];
      int c = lerpColor(farbe, dunkel, 0.25 + 0.5 * q3);
      z.linie(tx, ty, ex, ey, max(0.3 * punkt, 0.26 * w.pm[k]), c);
      z.kreis(ex, ey, max(0.5 * punkt, kopf), c);
    }
  }
}

// Zellkörper: erst die Kugel, nach den Astansätzen (vorne) nur noch ihr weiches Licht,
// so verschmelzen die Äste mit dem Körper
void zeichneKern(Ziel z, Neuron w, boolean voll, boolean vorne) {
  float r = w.kern * w.pm[0] * constrain((wachstum - w.start) / 0.12, 0, 1), l = w.licht[0];
  if (r <= 0) return;
  int f = nebel(w.farbe(), w.pt[0]);
  if (l > 0.03) f = nebel2(signalFarbe(f, l), lerp(w.pt[0], -weite, 1 - min(1, l * 4)));
  if (!vorne) {
    kugel(z, w.px[0], w.py[0], r, f, voll);
    return;
  }
  int hoch = lerpColor(f, 0xffFFFFFF, 0.55);
  int stufen = voll ? constrain(round(r / 0.6), 14, 70) : 6;
  for (int i = 0; i < stufen; i++) {
    float t = i / float(stufen - 1), q = r * 0.92 * (1 - 0.92 * t);
    int c = t < 0.4 ? f : lerpColor(f, hoch, (t - 0.4) / 0.6);
    z.kreis(w.px[0] - 0.3 * (r - q), w.py[0] - 0.4 * (r - q), 2 * q, alpha(c, 5.5 / stufen * (0.12 + t)));   // baut sich zur Mitte hin auf
  }
}

// Weicher Lichtschein um alles, was gerade leuchtet
PImage leuchten(boolean voll) {
  int b = 550, h = 389;
  float[][] f = new float[4][b * h];
  float m = b / bildB;
  boolean etwas = false;
  int[] p = PAL[palette];
  for (Neuron w : netz) for (int i = 0; i < w.n; i++) {
    float l = w.licht[i], stark = 0;
    int c;
    if (l > 0.05) {
      stark = l * l * w.pm[i] * m * (i == 0 ? 45 : 3.2 + 1.8 * w.r[i]);
      c = signalFarbe(p[3], max(l, 0.56));
    } else if (i == 0 && dunklerGrund && wachstum > w.start) {
      stark = 1.5 * w.kern * w.pm[0] * m;                   // Zellkörper glimmen
      c = w.farbe();
    } else continue;
    int u = int(w.px[i] * m), v = int(w.py[i] * m);
    if (u < 0 || v < 0 || u >= b || v >= h) continue;
    stark *= 1 - 0.6 * rNebel.wert * constrain((w.pt[i] + weite) / (2 * weite), 0, 1);
    int q = v * b + u;
    for (int k = 0; k < 3; k++) f[k][q] += ((c >> (16 - 8 * k)) & 255) * stark;
    f[3][q] += stark;
    etwas = true;
  }
  if (!etwas) return null;
  PImage g = createImage(b, h, ARGB);
  g.loadPixels();
  float[][] eng = new float[4][];
  for (int k = 0; k < 4; k++) {
    for (int d = 0; d < 2; d++) weich(f[k], b, h, 2);
    eng[k] = f[k].clone();
    for (int d = 0; d < 2; d++) weich(f[k], b, h, 13);
    for (int i = 0; i < b * h; i++) f[k][i] = eng[k][i] * 0.55 + f[k][i] * 2.4;
  }
  float kraft = dunklerGrund ? 0.9 : 0.5;
  for (int i = 0; i < b * h; i++) {
    float a = f[3][i];
    if (a < 0.002) continue;
    float deck = kraft * (1 - exp(-a * 0.9)) + (((i * 7919L) % 997) / 997.0 - 0.5) / 255;
    g.pixels[i] = alpha((int(constrain(f[0][i] / a, 0, 255)) << 16) | (int(constrain(f[1][i] / a, 0, 255)) << 8) | int(constrain(f[2][i] / a, 0, 255)), deck);
  }
  g.updatePixels();
  return g;
}

// Gleitender Mittelwert, waagrecht und senkrecht
void weich(float[] f, int b, int h, int r) {
  float[] t = new float[max(b, h)];
  for (int richtung = 0; richtung < 2; richtung++) {
    int l = richtung == 0 ? b : h, z = richtung == 0 ? h : b, sp = richtung == 0 ? 1 : b, zs = richtung == 0 ? b : 1;
    for (int j = 0; j < z; j++) {
      float s = 0;
      for (int i = -r; i <= r; i++) s += f[j * zs + constrain(i, 0, l - 1) * sp];
      for (int i = 0; i < l; i++) {
        t[i] = s / (2 * r + 1);
        s += f[j * zs + min(l - 1, i + r + 1) * sp] - f[j * zs + max(0, i - r) * sp];
      }
      for (int i = 0; i < l; i++) f[j * zs + i * sp] = t[i];
    }
  }
}

// =====================================================================
//  Zeichenziele: Bildschirm, Druckbild oder SVG
// =====================================================================
interface Ziel {
  void flaeche(float[] x, float[] y, int n, int farbe);
  void linie(float x0, float y0, float x1, float y1, float dicke, int farbe);
  void kreis(float x, float y, float d, int farbe);
  void bild(PImage p, float x, float y, float b, float h);
}

class Leinwand implements Ziel {
  PGraphics pg;
  Leinwand(PGraphics pg) {
    this.pg = pg;
    pg.strokeCap(ROUND);
    pg.strokeJoin(ROUND);
  }
  public void flaeche(float[] x, float[] y, int n, int farbe) {
    pg.noStroke();
    pg.fill(farbe);
    pg.beginShape();
    for (int i = 0; i < n; i++) pg.vertex(x[i], y[i]);
    pg.endShape(CLOSE);
  }
  public void linie(float x0, float y0, float x1, float y1, float dicke, int farbe) {
    pg.stroke(farbe);
    pg.strokeWeight(dicke);
    pg.line(x0, y0, x1, y1);
  }
  public void kreis(float x, float y, float d, int farbe) {
    pg.noStroke();
    pg.fill(farbe);
    pg.ellipse(x, y, d, d);
  }
  public void bild(PImage p, float x, float y, float b, float h) {
    pg.image(p, x, y, b, h);
  }
}

class Vektor implements Ziel {
  PrintWriter o;
  Vektor(PrintWriter o) {
    this.o = o;
  }
  String farbe(String art, int c) {
    float a = (c >>> 24) / 255.0;
    return art + "=\"#" + hex(c, 6) + "\"" + (a < 0.995 ? " " + art + "-opacity=\"" + zahl(a) + "\"" : "");
  }
  public void flaeche(float[] x, float[] y, int n, int c) {
    StringBuilder s = new StringBuilder("<path " + farbe("fill", c) + " d=\"");
    for (int i = 0; i < n; i++) s.append(i == 0 ? "M" : "L").append(zahl(x[i])).append(' ').append(zahl(y[i]));
    o.println(s.append("z\"/>"));
  }
  public void linie(float x0, float y0, float x1, float y1, float dicke, int c) {
    o.println("<path " + farbe("stroke", c) + " stroke-width=\"" + zahl(dicke) + "\" d=\"M" + zahl(x0) + " " + zahl(y0) + "L" + zahl(x1) + " " + zahl(y1) + "\"/>");
  }
  public void kreis(float x, float y, float d, int c) {
    o.println("<circle " + farbe("fill", c) + " cx=\"" + zahl(x) + "\" cy=\"" + zahl(y) + "\" r=\"" + zahl(d / 2) + "\"/>");
  }
  public void bild(PImage p, float x, float y, float b, float h) {
    p.loadPixels();
    BufferedImage bi = new BufferedImage(p.width, p.height, p == hintergrund ? BufferedImage.TYPE_INT_RGB : BufferedImage.TYPE_INT_ARGB);
    bi.setRGB(0, 0, p.width, p.height, p.pixels, 0, p.width);
    java.io.ByteArrayOutputStream aus = new java.io.ByteArrayOutputStream();
    try {
      ImageIO.write(bi, "png", aus);
    }
    catch (java.io.IOException e) {
      throw new RuntimeException(e);
    }
    o.println("<image x=\"" + x + "\" y=\"" + y + "\" width=\"" + b + "\" height=\"" + h + "\" preserveAspectRatio=\"none\" href=\"data:image/png;base64,"
      + java.util.Base64.getEncoder().encodeToString(aus.toByteArray()) + "\"/>");
  }
}

String zahl(float v) {
  return "" + round(v * 100) / 100.0;
}

// =====================================================================
//  Überraschung und Export
// =====================================================================
void ueberraschung() {
  seed = System.nanoTime() % 1000000;
  java.util.Random q = new java.util.Random(seed);
  q.nextFloat();
  aufbau = q.nextInt(AUFBAU.length);
  zelltyp = q.nextInt(ZELLTYP.length);
  palette = q.nextFloat() < 0.4 ? PAL.length - 1 : q.nextInt(PAL.length - 1);
  float dichte = q.nextFloat();
  rZahl.wert = round(9 + 41 * dichte * dichte);
  rGroesse.wert = round(lerp(210, 85, dichte) * (0.8 + 0.4 * q.nextFloat()));
  rZweige.wert = 0.5 + 1.2 * q.nextFloat();
  rVerb.wert = 2 + q.nextInt(8);
  rNach.wert = 10 + q.nextInt(70);
  rReiz.wert = 0.4 + 1.4 * q.nextFloat();
  rDrehung.wert = -180 + q.nextInt(360);
  rNeigung.wert = -25 + q.nextInt(60);
  if (aufbau == 5) rDrehung.wert = -40 + q.nextInt(80);
  rZoom.wert = dichte > 0.45 && q.nextFloat() < 0.4 ? 1.7 + 1.2 * q.nextFloat() : 0.95 + 0.5 * q.nextFloat();
  rNebel.wert = 0.5 + 0.45 * q.nextFloat();
  rUnscharf.wert = q.nextFloat() < 0.25 ? 0 : 0.3 + 0.7 * q.nextFloat();
  pause = false;
  neustart();
}

void exportieren(char art) {
  String name = "export/neuronen-" + seed + "-" + PAL_NAME[palette].toLowerCase() + "-"
    + nf(hour(), 2) + nf(minute(), 2) + nf(second(), 2);
  try {
    schreibeRezept(name + ".txt");
    if (art == '3') {
      File f = saveFile(name + ".svg");
      PrintWriter o = new PrintWriter(f, "UTF-8");
      o.println("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + DRUCK_MM_B + "mm\" height=\"" + DRUCK_MM_B / sqrt(2)
        + "mm\" viewBox=\"0 0 1100 " + 1100 / sqrt(2) + "\" stroke-linecap=\"round\">");
      feinheit = 4;
      zeichneNetz(new Vektor(o), 1100, 1100 / sqrt(2), true, 2);
      feinheit = 3;
      o.println("</svg>");
      o.close();
      melde("Gespeichert: " + f.getName());
      return;
    }
    int b = round(DRUCK_MM_B / 25.4 * DRUCK_DPI), h = round(b / sqrt(2));
    PGraphics pg = createGraphics(b, h);
    pg.beginDraw();
    feinheit = 9;                 // im Druck dürfen keine Ecken zu sehen sein
    maxStufen = 22;
    zeichneNetz(new Leinwand(pg), b, h, true, 2);
    feinheit = 3;
    maxStufen = 6;
    pg.endDraw();
    pg.loadPixels();
    File f = saveFile(name + (art == '1' ? ".png" : ".tif"));
    schreibeBild(pg.pixels, b, h, f, art == '1' ? "png" : "tiff");
    melde("Gespeichert: " + f.getName());
  }
  catch (OutOfMemoryError e) {
    melde("Zu wenig Speicher: in den Einstellungen 2048 MB erlauben");
  }
  catch (Exception e) {
    e.printStackTrace();
    melde("Export fehlgeschlagen, siehe Konsole");
  }
}

// Alle Einstellungen neben das Bild legen, damit es sich wiederholen lässt
void schreibeRezept(String name) throws Exception {
  PrintWriter o = new PrintWriter(saveFile(name), "UTF-8");
  o.println("Seed: " + seed);
  o.println("Aufbau: " + AUFBAU[aufbau]);
  o.println("Zelltyp: " + ZELLTYP[zelltyp]);
  o.println("Palette: " + PAL_NAME[palette]);
  o.println("Wachstum: " + wachstum + ", Signaltakt: " + takt + ", Dornen: " + dornen);
  for (Regler r : regler) o.println(r.name + ": " + r.wert);
  o.close();
}

// PNG oder TIFF mit eingetragener Druckauflösung
void schreibeBild(int[] pix, int b, int h, File f, String format) throws Exception {
  int[] masken = {0xff0000, 0xff00, 0xff};
  WritableRaster r = Raster.createPackedRaster(new DataBufferInt(pix, pix.length), b, h, b, masken, null);
  BufferedImage bild = new BufferedImage(new DirectColorModel(24, 0xff0000, 0xff00, 0xff), r, false, null);
  ImageWriter w = ImageIO.getImageWritersByFormatName(format).next();
  ImageWriteParam param = w.getDefaultWriteParam();
  if (format.equals("tiff")) {
    param.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
    param.setCompressionType("LZW");
  }
  IIOMetadata meta = w.getDefaultImageMetadata(new ImageTypeSpecifier(bild), param);
  if (format.equals("png")) {
    IIOMetadataNode wurzel = new IIOMetadataNode("javax_imageio_png_1.0");
    IIOMetadataNode phys = new IIOMetadataNode("pHYs");
    String ppm = str(round(DRUCK_DPI / 0.0254));
    phys.setAttribute("pixelsPerUnitXAxis", ppm);
    phys.setAttribute("pixelsPerUnitYAxis", ppm);
    phys.setAttribute("unitSpecifier", "meter");
    wurzel.appendChild(phys);
    meta.mergeTree("javax_imageio_png_1.0", wurzel);
  } else {
    IIOMetadataNode wurzel = new IIOMetadataNode("javax_imageio_1.0");
    IIOMetadataNode dim = new IIOMetadataNode("Dimension");
    String[] achsen = {"HorizontalPixelSize", "VerticalPixelSize"};
    for (String a : achsen) {
      IIOMetadataNode k = new IIOMetadataNode(a);
      k.setAttribute("value", "" + 25.4 / DRUCK_DPI);
      dim.appendChild(k);
    }
    wurzel.appendChild(dim);
    meta.mergeTree("javax_imageio_1.0", wurzel);
  }
  ImageOutputStream aus = ImageIO.createImageOutputStream(f);
  w.setOutput(aus);
  w.write(null, new IIOImage(bild, null, meta), param);
  aus.close();
  w.dispose();
}

// =====================================================================
//  Bedienung
// =====================================================================
class Regler {
  String name;
  float von, bis, wert;
  boolean ganz;
  int y;
  Regler(String name, float von, float bis, float wert, boolean ganz, int y) {
    this.name = name;
    this.von = von;
    this.bis = bis;
    this.wert = wert;
    this.ganz = ganz;
    this.y = y;
  }
  void zeichne() {
    float x0 = BILD_B + 18, b = PANEL - 36;
    fill(60);
    textAlign(LEFT, BASELINE);
    text(name, x0, y);
    textAlign(RIGHT, BASELINE);
    text(ganz ? str(int(wert)) : nf(wert, 0, 1), x0 + b, y);
    stroke(190);
    strokeWeight(3);
    line(x0, y + 12, x0 + b, y + 12);
    float xk = map(wert, von, bis, x0, x0 + b);
    stroke(90, 130, 140);
    line(x0, y + 12, xk, y + 12);
    noStroke();
    fill(50, 90, 100);
    ellipse(xk, y + 12, 12, 12);
  }
  void setze(float mx) {
    float w = constrain(map(mx, BILD_B + 18, BILD_B + PANEL - 18, von, bis), von, bis);
    wert = ganz ? round(w) : w;
  }
}

Regler neuerRegler(String n, float von, float bis, float wert, boolean ganz, int y) {
  Regler r = new Regler(n, von, bis, wert, ganz, y);
  regler.add(r);
  return r;
}

class Knopf {
  String name;
  char taste;
  int x, y;
  Knopf(String name, char taste, int x, int y) {
    this.name = name;
    this.taste = taste;
    this.x = x;
    this.y = y;
  }
  boolean drin() {
    return mouseX >= x && mouseX < x + PANEL - 36 && mouseY >= y && mouseY < y + 20;
  }
  void zeichne() {
    noStroke();
    fill(drin() ? 215 : 228);
    rect(x, y, PANEL - 36, 20, 4);
    fill(50);
    textAlign(LEFT, CENTER);
    String t = name;
    if (taste == ' ' && pause) t = "Weiter";
    if (taste == 'd') t += ": " + AUFBAU[aufbau];
    if (taste == 'c') t += ": " + ZELLTYP[zelltyp];
    if (taste == 'p') t += ": " + PAL_NAME[palette];
    if (taste == 's') t += ": " + (signale ? "an" : "aus");
    if (taste == 'o') t += ": " + (dornen ? "an" : "aus");
    if (taste == 'k') t += ": " + (fahrt ? "an" : "aus");
    if (taste == 'v' && video) t = "Aufnahme läuft … beenden";
    text(t, x + 10, y + 9);
    fill(140);
    textAlign(RIGHT, CENTER);
    text(taste == ' ' ? "Leer" : str(taste).toUpperCase(), x + PANEL - 46, y + 9);
  }
}

void zeichnePanel() {
  noStroke();
  fill(243);
  rect(BILD_B, 0, PANEL, height);
  fill(40);
  textAlign(LEFT, BASELINE);
  text("Netz " + seed + (wachstum < 1 ? ", wächst " + int(wachstum * 100) + " %" : ", Takt " + takt) + (pause ? ", Pause" : ""), BILD_B + 18, 28);
  for (Regler r : regler) r.zeichne();
  for (Knopf k : knoepfe) k.zeichne();
  fill(150, 60, 40);
  textAlign(LEFT, BASELINE);
  if (auftrag != 0) text("Export läuft …", BILD_B + 18, height - 6);
  else if (millis() < meldungBis) text(meldung, BILD_B + 18, height - 20, PANEL - 20, 20);
}

void melde(String t) {
  println(t);
  meldung = t;
  meldungBis = millis() + 8000;
}

void aktion(char k) {
  if (auftrag != 0) return;
  neuZeichnen = true;
  if (k == ' ') pause = !pause;
  if (k == 'z') ueberraschung();
  if (k == 'n') {
    seed = System.nanoTime() % 1000000;
    neustart();
  }
  if (k == 'r') vonVorne();
  if (k == 'd') {
    aufbau = (aufbau + 1) % AUFBAU.length;
    neustart();
  }
  if (k == 'c') {
    zelltyp = (zelltyp + 1) % ZELLTYP.length;
    neustart();
  }
  if (k == 'p') {
    palette = (palette + 1) % PAL.length;
    baueHintergrund();
  }
  if (k == 's') {
    signale = !signale;
    if (!signale) {
      impulse.clear();
      for (Neuron n : netz) {
        java.util.Arrays.fill(n.licht, 0);
        n.feuert = -1;
      }
    }
  }
  if (k == 'o') dornen = !dornen;
  if (k == 'k') fahrt = !fahrt;
  if (k == '1' || k == '2' || k == '3') auftrag = k;
  if (k == 'v') {
    video = !video;
    if (video) {
      videoOrdner = "video/" + seed + "-" + nf(hour(), 2) + nf(minute(), 2) + nf(second(), 2);
      videoBild = 0;
      pause = false;
    } else melde(videoBild + " Einzelbilder gespeichert");
  }
}

void keyPressed() {
  if (key != CODED) aktion(Character.toLowerCase(key));
}

void mousePressed() {
  for (Regler r : regler) if (mouseX > BILD_B + 8 && abs(mouseY - r.y - 10) < 12) aktiv = r;
  if (aktiv != null) aktiv.setze(mouseX);
  for (Knopf k : knoepfe) if (k.drin()) aktion(k.taste);
  neuZeichnen = true;
}

void mouseDragged() {
  if (aktiv != null) aktiv.setze(mouseX);
  else if (mouseX < BILD_B) {     // im Bild ziehen dreht die Ansicht
    rDrehung.wert += (mouseX - pmouseX) * 0.35;
    if (rDrehung.wert > 180) rDrehung.wert -= 360;
    if (rDrehung.wert < -180) rDrehung.wert += 360;
    rNeigung.wert = constrain(rNeigung.wert - (mouseY - pmouseY) * 0.35, -90, 90);
  }
  neuZeichnen = true;
}

void mouseWheel(MouseEvent e) {
  if (mouseX < BILD_B) rZoom.wert = constrain(rZoom.wert * pow(0.93, e.getCount()), 0.4, 5);
  neuZeichnen = true;
}

void mouseReleased() {            // diese Regler verändern das Netz selbst
  if (aktiv == rZahl || aktiv == rGroesse || aktiv == rZweige || aktiv == rVerb) {
    float w = wachstum;
    neustart();
    if (w >= 1) wachstum = 1;
  }
  aktiv = null;
}
