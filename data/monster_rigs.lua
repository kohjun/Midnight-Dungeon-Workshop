-- 원화 좌표(뒤집기 전, 0~1). split = 양발 사이, hip = 다리가 시작되는 높이.
-- grip = 손의 회전축, tip = 들어 올릴 끝부분, shoulder = 반대쪽 팔의 중심과 반경.
return {
    goblin = {
        hip = 0.62, split = 0.35, toe = 0.105, stride = 2.45,
        grip = { 0.59, 0.61 }, tip = { 0.92, 0.45 }, shoulder = { 0.26, 0.51, 0.18, 0.26 },
    },
    ogre = {
        hip = 0.70, split = 0.40, toe = 0.084, stride = 1.80,
        grip = { 0.49, 0.62 }, tip = { 0.92, 0.38 }, shoulder = { 0.22, 0.45, 0.22, 0.32 },
    },
    skeleton = {
        hip = 0.61, split = 0.62, toe = 0.105, stride = 2.20,
        grip = { 0.30, 0.59 }, tip = { 0.06, 0.85 }, shoulder = { 0.88, 0.51, 0.19, 0.26 },
    },
    shield_bearer = {
        hip = 0.65, split = 0.58, toe = 0.055, stride = 1.45,
        shoulder = { 0.81, 0.44, 0.26, 0.53 },
    },
    mid_tank = {
        hip = 0.68, split = 0.61, toe = 0.073, stride = 1.70,
        grip = { 0.49, 0.56 }, tip = { 0.15, 0.51 }, shoulder = { 0.75, 0.36, 0.23, 0.25 },
    },
    mid_rusher = { hip = 0.48, split = 0.58, toe = 0.14, stride = 3.4 },
    gatekeeper_golem = {
        hip = 0.70, split = 0.56, toe = 0.06, stride = 1.55,
        shoulder = { 0.16, 0.65, 0.17, 0.41 },
    },
    greed_raider = {
        hip = 0.72, split = 0.55, toe = 0.085, stride = 1.9,
        grip = { 0.83, 0.46 }, tip = { 0.94, 0.14 }, shoulder = { 0.25, 0.40, 0.23, 0.32 },
    },
    slime = { jelly = true, stride = 1.70 },
}
