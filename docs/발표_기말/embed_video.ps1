# 장표 5에 시연 영상(mp4)을 pptx 안에 직접 넣는다(PowerPoint 가 직접 넣은 것과 같은 방식).
# 쓰는 법(보통은 build_deck.py 가 알아서 부른다):
#   powershell -NoProfile -ExecutionPolicy Bypass -File embed_video.ps1 -Pptx <pptx 경로> -Video <mp4 경로>
# 하는 일: 장표 5의 "영상 틀"·"재생 버튼"·"재생 삼각형"(파일 링크용 모양)을 지우고, 같은 자리에 영상을 넣는다.
# 영상을 넣은 뒤 "전체 화면으로 재생" 표시는 build_deck.py 가 파일을 고쳐서 붙인다(PowerPoint 개체 모델에 없다).
# PowerPoint 가 이미 그 파일을 열고 있으면 저장하지 못하니 먼저 닫는다.
param(
    [Parameter(Mandatory = $true)][string]$Pptx,
    [Parameter(Mandatory = $true)][string]$Video
)
$ErrorActionPreference = "Stop"
$Pptx = (Resolve-Path $Pptx).Path
$Video = (Resolve-Path $Video).Path
$wasRunning = [bool](Get-Process POWERPNT -ErrorAction SilentlyContinue)
$ppt = New-Object -ComObject PowerPoint.Application
try {
    $pres = $ppt.Presentations.Open($Pptx, $false, $false, $false)   # 읽기 전용 아님, 제목 있음, 창 없음
    $sl = $pres.Slides.Item(5)
    foreach ($n in @("영상 틀", "재생 버튼", "재생 삼각형")) {
        try { $sl.Shapes.Item($n).Delete() } catch { }
    }
    $pt = 72.0
    # 장표 5 왼쪽 영상 자리: 가로 6.8인치 x 세로 3.825인치(16:9), 안내 글 "시연 영상" 위
    $m = $sl.Shapes.AddMediaObject2($Video, $false, $true, 0.7 * $pt, 2.2 * $pt, 6.8 * $pt, 3.825 * $pt)
    $m.Name = "시연 영상"
    $m.AlternativeText = "시연 영상: 복귀 미션(이번에 할 일 적기, 다른 앱으로 나가기, 3분 뒤 앱이 올라와 따라 쓰기, 이유 고르기와 요약), 약 31초"
    $name = $m.Name
    $pres.Save()
    $pres.Close()
    "영상 넣음: $name"
}
finally {
    if (-not $wasRunning -and $ppt.Presentations.Count -eq 0) { $ppt.Quit() }
}
