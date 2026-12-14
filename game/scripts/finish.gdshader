shader_type spatial;

// Physically shaded, in metre coordinates so grain density is independent of panel size.
uniform vec4 paint : source_color;
uniform float metal : hint_range(0,1);
uniform float polish : hint_range(0,1);
uniform sampler2D field : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool retracting = false;
uniform bool panel = false;
varying float rack_x;
uniform bool floor_plate = false;
varying vec3 machine;
varying vec3 axes;
varying vec3 dimensions;
varying vec3 local_p;
varying float bevel;

void vertex(){
	vec3 extent = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	rack_x = (MODEL_MATRIX*vec4(VERTEX,1.0)).x;
	local_p = VERTEX;
	axes = abs(NORMAL);
	dimensions = extent;
	bevel = 0.0;
	if(panel){
		float edge = clamp(min(extent.x,min(extent.y,extent.z))*0.16,0.002,0.048);
		vec3 inner = vec3(0.5)-edge/extent;
		VERTEX = sign(VERTEX)*mix(inner,vec3(0.5),step(vec3(0.49),abs(VERTEX)));
		local_p = VERTEX;
		bevel = smoothstep(1.1,1.4,dot(axes,vec3(1.0)));
		NORMAL = normalize(NORMAL*extent);
		// Per-module local coordinates keep the wear fixed to doors and transit racks.
		machine = VERTEX * extent + vec3(0.349,0.757,0.479)*dot(extent,vec3(1.47,0.82,0.17));
	} else {
		machine = VERTEX * extent;
	}
}

void fragment(){
	if(retracting && (rack_x > 3.59 || rack_x < -11.0)){discard;}
	vec3 p = machine;
	vec2 uv = (axes.y>axes.x && axes.y>axes.z)? p.xz : (axes.x>axes.z? p.zy:p.xy);
	vec3 fine = texture(field,uv*0.63).rgb;
	vec3 mottling = texture(field,uv*0.167+0.37).rgb;
	float scratches = clamp(fine.g*1.04+mottling.g*0.39,0.0,1.0);
	float grade = 0.88+(fine.r-0.5)*0.15+(mottling.r-0.5)*0.29+(fine.b-0.5)*0.085;
	vec3 col = paint.rgb*grade;
	float ridge = 0.0;
	if(panel){
		vec3 side = (0.5-abs(local_p))*dimensions;
		float inset = max(min(side.x,side.y),min(max(side.x,side.y),side.z));
		float border = 1.0-smoothstep(0.00,0.092,inset);
		col *= 1.0-border*(0.28+fine.r*0.18);
		float fleck = smoothstep(0.69,0.94,fine.r+fine.g)*border;
		scratches = clamp(scratches+fleck*0.55+bevel*0.19,0.0,1.0);
		if(floor_plate && axes.y>0.95){
			vec2 grid = mat2(vec2(0.707,0.707),vec2(-0.707,0.707))*uv*19.0;
			float mark = min(abs(fract(grid.x)-0.5),abs(fract(grid.y)-0.5));
			ridge = (1.0-smoothstep(0.025,0.11,mark))*(1.0-smoothstep(0.15,0.52,length(fwidth(grid))));
			col *= 1.0-ridge*0.34;
		}
	}
	ALBEDO = mix(col,vec3(0.26,0.29,0.31),scratches*0.48);
	METALLIC = clamp(metal+scratches*0.5,0.0,0.98);
	ROUGHNESS = clamp(polish+(fine.r-0.5)*0.19+(fine.b-0.5)*0.115+(mottling.r-0.5)*0.22-0.09*bevel+0.13*scratches,0.24,0.91);
	SPECULAR = 0.49;
	// Screen-space derivatives of the height field avoid a UV seam on the imported parts.
	float height = fine.b*0.000135+fine.r*0.00039-scratches*0.00029-ridge*0.00065;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy,NORMAL);
	vec3 r2 = cross(NORMAL,dx);
	float det = dot(dx,r1);
	vec3 grad = (dFdx(height)*r1+dFdy(height)*r2)*sign(det);
	NORMAL = normalize(NORMAL-grad/max(abs(det),0.00000001));
}
