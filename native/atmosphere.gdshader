shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, depth_draw_never;
uniform int world;
uniform float phase;
uniform vec3 energy;
varying vec3 ray;

void vertex(){ray=VERTEX;}
void fragment(){
	vec3 d=normalize(ray);
	float swell=0.65+0.35*energy.x;
	vec3 sky=vec3(0.001,0.001,0.006);
	float waves=sin(6.*d.x+phase*0.17+cos(d.z*4.))+sin(7.*d.z+phase*0.11+d.y*4.);
	float veil=exp(-9.*abs(d.y+waves*0.086));
	if(world==0){
		sky+=vec3(0.045,0.009,0.092)*veil*swell;
	}else if(world==1){
		sky+=vec3(0.066,0.031,0.21)*veil;
		sky+=vec3(0.15,0.026,0.20)*exp(-7.0*abs(d.y))*swell;
		sky+=vec3(0.56,0.13,0.045)*pow(max(0.0,-d.z),24.0)*swell;
	}else if(world==2){
		float core=pow(abs(d.z),32.0);
		sky+=vec3(0.065,0.016,0.094)*veil*(0.6+0.4*cos(22.*waves+phase*0.08));
		float plane=dot(d,normalize(vec3(-0.25,0.92,-0.14)));
		sky+=vec3(0.021,0.013,0.096)*exp(-5.0*abs(plane));
		sky+=vec3(0.36,0.092,0.03)*core*core*swell;
	}else if(world==3){
		sky+=vec3(0.01,0.073,0.082)*veil*(0.2+energy.y*0.3);
		float rays=sin(18.0*d.x+phase*0.32+sin(5.0*d.z))*sin(7.0*d.z-phase*0.4);
		sky+=vec3(0.0,0.135,0.224)*pow(0.55+0.45*d.y,3.0)*(0.95+rays*0.21+0.32*energy.y);
	}
	ALBEDO=sky;
	ALPHA=1.0;
}
