shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D photograph : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear, repeat_enable;
uniform sampler2D screen_light : source_color, filter_linear, repeat_disable;
uniform float facing;
uniform float nearby;
uniform float distant;
uniform float exposure;
uniform bool cinema;
uniform bool lake;
uniform bool reactive;
uniform int packing;
uniform vec3 origin;
varying vec3 direction;
varying vec3 bounce;
vec2 panorama(vec3 d){
	return vec2(facing+atan(d.x,-d.z)/TAU,clamp(0.5-asin(clamp(d.y,-1.0,1.0))/PI,0.001,0.999));
}
void vertex(){
	vec3 d=normalize(VERTEX);
	float inv=textureLod(relief,panorama(d),0.).r;
	// Converge at the poles so the wrap stays closed in both eyes.
	inv=mix(inv,d.y>0.?0.26:0.92,smoothstep(.94,1.,abs(d.y)));
	if(lake)inv*=1.-smoothstep(-.25,.02,d.y);
	float radius=1./mix(1./distant,1./nearby,inv);
	VERTEX=d*radius;
	direction=VERTEX;
	bounce=vec3(0.);
	if(reactive){
		vec2 scale=vec2(packing==1?0.5:1.,packing==2?0.5:1.);
		vec2 uv=vec2(0.5)+d.xy*vec2(0.21,-0.15);
		for(int i=-1;i<=1;i++)bounce+=textureLod(screen_light,(uv+vec2(float(i)*0.17,0.0))*scale,0.).rgb/3.;
	}
}
void fragment(){
	vec3 d=normalize(direction);
	vec2 uv=panorama(d);
	vec2 dx=dFdx(uv),dy=dFdy(uv);
	dx.x-=round(dx.x);dy.x-=round(dy.x);
	vec3 c=textureGrad(photograph,uv,dx,dy).rgb;
	if(cinema){
		// A matte replaces the photographed projection when the user moves
		// the virtual display away from its default position.
		vec2 p=d.xy/max(0.01,-d.z);
		float matte=1.-smoothstep(0.0,0.009,max(abs(p.x)-0.498,abs(p.y-0.06)-0.235));
		c=mix(c,vec3(0.014,0.015,0.023),matte);
	}
	float lum=dot(c,vec3(.2126,.7152,.0722));
	c=mix(c,vec3(lum),cinema?0.23:0.09);
	c*=mix(vec3(.77,.86,1.04),vec3(1.0),smoothstep(0.,.7,lum));
	float light=(0.12+0.48*lum)*(1.-smoothstep(0.01,0.9,d.y));
	if(lake)light*=1.-smoothstep(-.5,-.04,d.y);
	ALBEDO=c*exposure*(reactive?0.63:1.)+light*bounce;
}
