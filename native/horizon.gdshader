shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, depth_draw_never;
varying vec3 dir;
uniform bool city;
float hash(vec2 p){
	vec3 p3=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float ridge(float x){
	float j=floor(x);
	return mix(hash(vec2(j,16.)),hash(vec2(j+1.,16.)),fract(x));
}
void vertex(){dir=VERTEX;}
void fragment(){
	vec3 d=normalize(dir);
	float a=atan(d.x,-d.z);
	float y=d.y;
	float ripple=0.;
	bool water=y< -0.075;
	if(water){
		float z=1.0/(-y+0.02);
		ripple=sin(z*70.0+TIME*1.4+sin(a*41.0))+sin(z*182.0-TIME+sin(64.0*a+z*7.0));
		y=-y-0.15+0.014*ripple;
		a+=ripple*0.005;
	}
	float t=max(0.,y);
	vec3 dusk=mix(vec3(0.76,0.24,0.115),vec3(0.24,0.117,0.26),smoothstep(-0.08,0.08,t));
	vec3 sky=mix(vec3(0.006,0.009,0.046),dusk,exp(-t*6.2));
	float haze=0.5+0.5*cos(a-0.95);
	sky*=0.42+0.8*haze;
	float cloud=ridge(a*2.+y*39.+TIME*0.009)*0.7+0.3*ridge(a*9.-y*80.);
	sky+=vec3(0.09,0.046,0.053)*smoothstep(0.35,0.8,cloud)*exp(-t*4.);
	vec2 stars=vec2(a,asin(clamp(y,-1.,1.)))*76.;
	float s=hash(floor(stars));
	sky+=smoothstep(0.965,1.,s)*(1.-smoothstep(0.,0.17,length(fract(stars)-0.5)))*smoothstep(0.12,0.48,y);
	vec2 m=vec2(a-0.99,y-0.32);
	float dist=length(m);
	sky+=vec3(0.92,0.70,0.50)*(1.-smoothstep(0.041,0.043,dist)+0.31*exp(-dist*12.));
	for(int i=0;i<3;i++){
		float f=float(i);
		float u=a*4.+f*10.;
		float h=0.055-0.05*f+ridge(u)*0.11+ridge(u*4.2)*0.044+ridge(u*10.)*0.018+ridge(u*42.)*0.008;
		vec3 hill=mix(vec3(0.104,0.075,0.162),vec3(0.006,0.013,0.036),f*0.5);
		if(city){
			float b=a*(8.+f*3.);
			float r=hash(vec2(floor(b),f));
			h=r*0.32-0.08*f;
			vec2 windows=vec2(b*6.,(y-h)*63.);
			if(hash(floor(windows))>0.59 && fract(windows.x)<0.56 && fract(windows.y)<0.45 && fract(b)<0.9)hill+=vec3(0.76,0.45,0.20)*r;
		}
		sky=mix(hill,sky,smoothstep(h-0.001,h+0.001,y));
	}
	if(water)sky=sky*(0.39+ripple*0.09)+vec3(0.006,0.014,0.038)+vec3(0.19,0.095,0.052)*exp(-abs(a-0.99)*17.)*max(0.,ripple);
	ALBEDO=sky;
}
