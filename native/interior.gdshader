shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 tint : source_color;
uniform bool lounge;
uniform bool cinema;
uniform int finish=0;
uniform vec3 origin;
uniform sampler2D screen_light : source_color, repeat_disable, filter_linear;
uniform bool reactive=false;
uniform int packing=0;
varying vec3 bounce;
varying vec3 point;
varying vec3 normal_world;

void vertex() {
	bounce=vec3(0.0);
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz-origin;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (reactive) {
		vec2 center=vec2(0.5+0.22*tanh(point.x),0.5-0.16*tanh(point.y));
		vec2 span=vec2(packing==1?0.5:1.0,packing==2?0.5:1.0);
		for(int i=-1;i<=1;i++){
			bounce+=textureLod(screen_light,(center+vec2(float(i),0.0)*0.155)*span,0.0).rgb/3.0;
		}
	}
}

void fragment() {
	vec3 n=normalize(normal_world);
	float shade=0.22+0.48*max(dot(n,normalize(vec3(-0.4,0.82,-0.32))),0.)+0.15*abs(n.z);
	float grain=fract(sin(dot(floor(point.xz*352.0)+floor(point.y*312.),vec2(41.21,13.75)))*1836.45);
	if(finish==1){
		float u=point.x*0.7+point.z+point.y*0.23;
		shade*=0.83+0.13*sin(118.*u+sin(16.*u+point.y*2.)*4.)+grain*0.13;
	}
	if(finish==2)shade*=0.84+grain*0.28;
	if(finish==3){
		float v=point.z+point.x;
		shade*=0.64+0.35*cos(v*28.)+0.15*cos(v*56.);
	}
	if(finish==4){
		vec2 p=abs(point.xz);
		float band=max(p.x*0.78,p.y);
		shade*=0.65+0.24*grain+0.15*sin((p.x+p.y)*30.)*cos((p.x-p.y)*30.);
		if(abs(band-1.54)<0.025||abs(band-1.65)<0.012)shade*=3.8;
	}
	float rim = min(min(UV.x, 1.0-UV.x), min(UV.y, 1.0-UV.y));
	float bevel = smoothstep(0.0, 0.025, rim);
	float glow = 0.0;
	if (lounge) {
		vec3 d = vec3(abs(point.x)-2.6, point.y-0.01, point.z+2.55);
		glow = 1.8 / (1.0 + dot(d,d));
	}
	if(cinema){
		vec3 q=vec3(abs(point.x)-4.75,point.y-0.42,mod(point.z+1.5,3.)-1.5);
		glow+=1.65/(0.25+dot(q,q));
		glow+=0.42*exp(-abs(point.y-2.7)*2.);
	}
	vec3 light = vec3(shade * (0.83 + 0.17 * bevel)) + vec3(1.0,0.56,0.29) * glow;
	if(lounge && n.y>0.95 && point.y< -1.5){
		vec2 delta=point.xz-vec2(0.,-1.61);
		light*=1.-0.68*exp(-dot(delta*vec2(1.35,2.4),delta*vec2(1.35,2.4)));
		light*=0.27+0.73*smoothstep(-0.12,0.35,max(abs(point.x)-1.95,abs(point.z-0.71)-0.75));
		light*=0.3+0.7*smoothstep(0.0,0.78,length(vec2(abs(point.x)-2.6,point.z+2.55)));
	}
	if(lounge)light+=vec3(0.22,0.27,0.55)*max(0.,n.x)*smoothstep(0.,4.2,-point.x);
	light *= 0.55+0.45*smoothstep(-1.0,2.0,point.y);
	if(finish==5 || max(max(tint.r,tint.g),tint.b)>0.72)light=vec3(1.2);
	if(finish==2)light+=0.19*pow(max(0.,1.-abs(dot(normalize(NORMAL),VIEW))),3.0);
	ALBEDO = tint.rgb * light + bounce * (0.065 + 0.28 * tint.rgb) * (0.78 + 0.22 * normal_world.z);
}
