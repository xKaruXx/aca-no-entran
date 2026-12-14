shader_type spatial;
uniform vec3 ceramic : source_color = vec3(.76,.81,.71);
uniform vec3 accent : source_color = vec3(.24,.46,.50);
uniform bool stone = false;
uniform bool terrace = false;
uniform bool garage = false;
uniform bool kitchen = false;
uniform bool laundry = false;
uniform bool workshop = false;
uniform float size = .5;
varying vec3 p;

float hash(vec2 x){
	return fract(sin(dot(x,vec2(271.71,101.33)))*4927.3);
}

void vertex(){
	p = VERTEX;
}

void fragment(){
	vec2 q = p.xz/size;
	if(terrace){
		q *= vec2(1.46,2.92);
		q.x += .5*mod(floor(q.y),2.);
	}
	vec2 c = floor(q);
	vec2 corner = abs(fract(q)-.5);
	float edge = max(corner.x,corner.y);
	float grain = hash(floor(p.xz*168.));
	float tile = hash(c);
	float aa = clamp(max(fwidth(q.x),fwidth(q.y)),.003,.09);
	float border = smoothstep(.488-aa*.55,.496+aa*.55,edge);
	vec3 body = ceramic*(.95+.05*tile);
	if(stone){
		body *= .89+.131*grain+.074*hash(floor(q*42.));
		float worn = sin(q.y*7.+sin(q.x*4.))*.14+sin(q.x*8.+q.y*3.)*.10;
		body *= 1.0+worn*.27;
		float aggregate = hash(floor(p.xz*42.+sin(4.*q)));
		body *= .985+.077*smoothstep(.76,.96,aggregate);
		body *= 1.-.065*smoothstep(.44,.49,edge);
		if(terrace){
			body *= mix(vec3(.78,.67,.71),vec3(1.18,1.06,.99),tile);
			body += .047*smoothstep(.36,.47,edge);
		}
		if(workshop){
			// Manchas, desconchados y vetas de árido del sótano.
			vec2 q2=p.xz+vec2(.027*sin(22.*p.z),.03*sin(24.*p.x));
			float d=length((q2-vec2(.9,-3.6))*vec2(.91,1.25));
			float stain=(1.-smoothstep(.31,.59,d+grain*.15));
			float paint=1.-smoothstep(.013,.033,abs(d-.617)+.012*grain);
			body=mix(body,vec3(.082,.056,.039),stain*.42+paint*.47);
			body*=.96+.051*sin(p.x*8.+5.*sin(p.z*3.))-.18*smoothstep(.938,.991,aggregate);
		}
		if(garage) {
			// Huellas de goma que se pierden bajo el auto.
			float dx = abs(abs(p.x+2.67)-1.01);
			float track = (1.-smoothstep(.081,.173,dx)) * (1.-smoothstep(-.83,2.4,p.y+p.z+grain*.29));
			float grooves = smoothstep(.13,.4,abs(fract(p.z*8.+dx*2.4)-.5));
			body *= 1.-track*(.13+.17*grooves)*(.62+.55*grain);
		}
	} else {
		float motif = smoothstep(.75-aa,.78+aa,corner.x+corner.y);
		body = mix(body,accent,motif);
		if(laundry){
			vec2 unit=abs(fract(q*.5)-.5);
			float trim=1.-smoothstep(.008,.024,abs(unit.x+unit.y-.254));
			body=mix(body,accent,.54*trim+.153*mod(c.x+c.y,2.));
		} else if(kitchen){
			float leaf = length((corner-vec2(.124,.124))*vec2(.89,1.21))+.25*abs(corner.x-corner.y);
			float rosette = (1.-smoothstep(.057-aa*.4,.082+aa*.4,leaf));
			body = mix(body,accent,.44*rosette+.56*(1.-smoothstep(.038,.067,length(corner))));
			body = mix(body,accent,.37*(1.-smoothstep(.01,.025,abs(edge-.409))));
		} else {
			body += vec3(.028,.049,.051)*sin(q.x*3.+q.y*1.7);
			body = mix(body,accent,.52*(1.-smoothstep(.017,.041,abs(length(.5-corner)-.192))));
		}
		body *= .96+.065*grain;
		body += .07*smoothstep(.39,.46,edge);
	}
	ALBEDO = mix(body,mix(body,accent*.58,stone ? .61 : .8),border);
	ROUGHNESS = stone ? .87 : .39;
}
