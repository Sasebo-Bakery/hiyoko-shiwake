shader_type canvas_item;
// 色付きフォントは文字色を変えてもグレーにならないため、描いた後の色から彩度を抜く

const vec3 LUMA_WEIGHTS = vec3(0.299, 0.587, 0.114);

void fragment() {
	COLOR.rgb = vec3(dot(COLOR.rgb, LUMA_WEIGHTS));
}
