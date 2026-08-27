// DA14535 USB DK — berço + tampa (contorno EXATO da placa, gerber + ODB++)
part      = "both";     // "base" | "cover" | "both"
lid_style = "inset";    // "overcap" (casca por fora) | "inset" (painel por dentro, com prateleira)

clear   = 0.4;   // folga de encaixe da placa por lado
wall    = 2.0;
floor_t = 1.5;
lip     = 5.0;   // altura da parede (modo overcap)
pcb_t   = 1.55;

// --- base ---
peg_mount      = true;
peg_usb        = false;
button_notches = true;
notch_w        = 7;

// --- janelas de acesso (posicoes do ODB++) ---
access_j3j4 = true;   // janela na tampa + rasgo no fundo, sobre J3 e J4
access_s1   = true;   // janela na tampa sobre o DIP switch S1
// janelas na tampa — simetricas sobre o centro y=-11.45 (J3 em y=0, J4 em y=-22.9)
J3W=[-34,-2,-14,2];   J4W=[-34,-24.9,-14,-20.9];   S1W=[-23.5,-19.8,-15.5,-3.0];  // S1: DIP 12pos 16.5x6mm a 270° — janela 8x16.8 cobre o corpo todo
access_leds = true;  led_d = 3;                    // furos circulares na tampa sobre os LEDs
LEDS = [[3.470,-4.200],[-43.365,-14.460]];         // D7 laranja, D8 verde (posicoes do ODB++)
J3S=[-34,-1.5,-14,1.5]; J4S=[-34,-24.4,-14,-21.4];                        // rasgos no fundo (pinos)
module rectcut(r,z0,z1) translate([r[0],r[1],z0]) cube([r[2]-r[0],r[3]-r[1],z1-z0]);

// --- tampa OVERCAP ---
cap_gap=0.25; cap_wall=2.0; cap_overlap=4.0; cap_head=0.8; cap_top_t=1.5;

// --- tampa INSET (painel interno sobre prateleira, cobrindo TODO o topo) ---
ledge_z  = 6.5;   // altura da prateleira (era 7.0; baixada p/ a tampa prensar a placa via USB; 6.0 foi baixo demais)
ledge_w  = 1.2;   // largura da prateleira
ilid_t   = 2;   // espessura do painel
ilid_gap = 0.25;  // folga do painel (menor = mais firme)

// --- trava da tampa (snap): bevel interno no topo da parede ---
snap       = true;
snap_d     = 0.5;   // quanto o bevel avanca p/ dentro (interferencia por lado = snap_d - ilid_gap)
snap_h     = 1.2;   // altura do bevel (rampa de retencao embaixo + entrada em cima)
snap_steps = 6;     // degraus da rampa (~altura de camada)
// com snap, a tampa afunda ate ficar rente ao topo da parede, sob o bevel
upper_h  = snap ? ilid_t + snap_h : 2;   // parede acima da prateleira

h_over  = floor_t + lip;                 // topo da parede no overcap
H       = (lid_style=="inset") ? ledge_z + upper_h : h_over;   // topo real da parede
cap_ceil= h_over + cap_head;

// ---------- contorno da placa ----------
pcb_pts = [[9.12,2.15],[-57.48,2.15],[-65.03,-2.95],[-65.03,-19.95],[-57.48,-25.05],[9.12,-25.05]];
notch_r=1.78; notch_top=[-48.855,2.244]; notch_bot=[-48.855,-25.144];
module pcb_profile(){ difference(){ polygon(pcb_pts);
  translate(notch_top) circle(r=notch_r,$fn=48); translate(notch_bot) circle(r=notch_r,$fn=48); } }
module outer2d() offset(delta=clear+wall) pcb_profile();
peg_top = 2.5;   // altura do pino acima do PCB (era 1)
peg_fit = 0.05;  // folga diametral na base do pino (era 0.2) — menor = mais justo
module peg(x,y,d) translate([x,y,floor_t]) cylinder(h=pcb_t+peg_top,d1=d-peg_fit,d2=d-peg_fit-0.4,$fn=32);

// ---------- BASE ----------
module base() {
  union() {
    difference() {
      linear_extrude(H) outer2d();
      translate([0,0,floor_t]) linear_extrude(H) offset(delta=clear) pcb_profile();       // cavidade da placa
      if (lid_style=="inset") {                                                            // alarga acima da prateleira
        translate([0,0,ledge_z]) linear_extrude(snap ? H-snap_h-ledge_z : H)
          offset(delta=clear+ledge_w) pcb_profile();
        // bevel: recorte escalonado que estreita p/ dentro (crista no meio) e reabre no topo
        if (snap) for (i=[0:snap_steps-1])
          translate([0,0,H-snap_h+i*snap_h/snap_steps])
            linear_extrude(snap_h/snap_steps+0.02)
              offset(delta=clear+ledge_w - snap_d*(1-abs((2*(i+0.5))/snap_steps-1))) pcb_profile();
      }
      // ponta USB: abre so ate a prateleira (no inset), p/ o topo continuar coberto
      translate([-80,-18.5,floor_t]) cube([15.7,14, (lid_style=="inset"? ledge_z-floor_t : H+2)]);
      if (button_notches){
        translate([-39.88-notch_w/2, 2.0,floor_t]) cube([notch_w,6,H+1]);                  // SW1
        translate([-39.88-notch_w/2,-28.0,floor_t]) cube([notch_w,6,H+1]);                 // SW2
      }
      if (access_j3j4){ rectcut(J3S,-1,floor_t+0.2); rectcut(J4S,-1,floor_t+0.2); }        // rasgos p/ pinos J3/J4
    }
    if (peg_mount) peg(6.19,-0.86,2.1);
    if (peg_usb){ peg(-62.522,-9.25,1.1); peg(-62.522,-13.75,1.1); }
  }
}

// ---------- TAMPA INSET (painel cobrindo o topo, com janelas de acesso) ----------
module inset_lid() {
  difference() {
    linear_extrude(ilid_t) offset(delta=clear+ledge_w-ilid_gap) pcb_profile();
    if (access_j3j4){ rectcut(J3W,-1,ilid_t+1); rectcut(J4W,-1,ilid_t+1); }   // janelas J3/J4
    if (access_s1)   rectcut(S1W,-1,ilid_t+1);                                 // janela S1
    if (access_leds) for (p=LEDS) translate([p[0],p[1],-1]) cylinder(h=ilid_t+2,d=led_d,$fn=32);
  }
}

// ---------- TAMPA OVERCAP ----------
module cover() {
  z0 = h_over - cap_overlap;
  difference() {
    union() {
      translate([0,0,z0]) linear_extrude(cap_ceil-z0)
        difference(){ offset(delta=cap_gap+cap_wall) outer2d(); offset(delta=cap_gap) outer2d(); }
      translate([0,0,cap_ceil]) linear_extrude(cap_top_t) offset(delta=cap_gap+cap_wall) outer2d();
    }
    translate([-98,-30,z0-1]) cube([31,60,cap_ceil+cap_top_t+2]);
    translate([11,-6,z0-1])   cube([7,12,cap_overlap+1.2]);
  }
}

module lid() { if (lid_style=="inset") inset_lid(); else cover(); }

// ---------- saida ----------
if (part=="base")  base();
if (part=="cover") lid();
if (part=="both")  { base(); translate([0,0,(lid_style=="inset"? ledge_z+4 : 12)]) lid(); }
