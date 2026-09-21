package ai.autonomous.mepodcast

import com.ryanheise.audioservice.AudioServiceActivity

// AudioServiceActivity thay cho FlutterActivity: nó giữ engine sống khi
// activity bị huỷ (khoá màn hình, xoay máy), nhờ đó tiếng không đứt và khay
// điều khiển vẫn bấm được sau khi app rời khỏi màn hình.
class MainActivity : AudioServiceActivity()
