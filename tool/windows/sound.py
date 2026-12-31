"""The sound of the machine's made-up speakers (VB-CABLE), whose other end can
be recorded. $1: speakers CHANNELS | hear SECONDS CHANNELS | share."""
import ctypes, sys
from ctypes import POINTER, c_uint, c_void_p, wintypes
import comtypes, numpy
from comtypes import COMMETHOD, GUID, HRESULT

RATE, MASKS = 48000, {2: 0x3, 6: 0x3F, 8: 0x63F}


class Device(comtypes.IUnknown):
    _iid_ = GUID('{D666063F-1587-4E43-81F1-B948E807363F}')
    _methods_ = [COMMETHOD([], HRESULT, 'Activate'), COMMETHOD([], HRESULT, 'OpenPropertyStore'), COMMETHOD([], HRESULT, 'GetId', (['out'], POINTER(wintypes.LPWSTR), 'id'))]


class Devices(comtypes.IUnknown):
    _iid_ = GUID('{A95664D2-9614-4F35-A746-DE8DB63617E6}')
    _methods_ = [COMMETHOD([], HRESULT, 'EnumAudioEndpoints'), COMMETHOD([], HRESULT, 'GetDefaultAudioEndpoint', (['in'], c_uint, 'flow'), (['in'], c_uint, 'role'), (['out'], POINTER(POINTER(Device)), 'device'))]


class Policy(comtypes.IUnknown):
    """What the Sound control panel sets a device's format with."""
    _iid_ = GUID('{F8679F50-850A-41CF-9C72-430F290290C8}')
    _methods_ = [COMMETHOD([], HRESULT, 'GetMixFormat'), COMMETHOD([], HRESULT, 'GetDeviceFormat'), COMMETHOD([], HRESULT, 'ResetDeviceFormat'),
                 COMMETHOD([], HRESULT, 'SetDeviceFormat', (['in'], wintypes.LPCWSTR, 'id'), (['in'], c_void_p, 'endpoint'), (['in'], c_void_p, 'mix'))]


class Format(ctypes.Structure):
    _pack_ = 1
    _fields_ = [('tag', wintypes.WORD), ('channels', wintypes.WORD), ('rate', wintypes.DWORD), ('bytes', wintypes.DWORD), ('align', wintypes.WORD), ('bits', wintypes.WORD), ('extra', wintypes.WORD),
                ('valid', wintypes.WORD), ('mask', wintypes.DWORD), ('kind', GUID)]


def form(channels, bits, kind):
    return Format(0xFFFE, channels, RATE, RATE * channels * bits // 8, channels * bits // 8, bits, 22, bits, MASKS[channels], GUID('{%08X-0000-0010-8000-00AA00389B71}' % kind))


def speakers(channels):
    devices = comtypes.CoCreateInstance(GUID('{BCDE0395-E52F-467C-8E3D-C4579291692E}'), Devices)
    policy = comtypes.CoCreateInstance(GUID('{870AF99C-171D-4F9E-AF0D-E63DF40C2BC9}'), Policy)
    for flow in (0, 1):
        name = devices.GetDefaultAudioEndpoint(flow, 0).GetId()
        policy.SetDeviceFormat(name, ctypes.byref(form(channels, 16, 1)), ctypes.byref(form(channels, 32, 3)))
    import sounddevice
    for kind in ('output', 'input'):
        device = sounddevice.query_devices(cable(sounddevice, kind))
        print(f"   {device['name']}: {device[f'max_{kind}_channels']} channels at {device['default_samplerate']:.0f}")


def cable(sounddevice, kind):
    """The cable through WASAPI, which shows its real channels."""
    api = next(n for n, a in enumerate(sounddevice.query_hostapis()) if 'WASAPI' in a['name'])
    return next(n for n, d in enumerate(sounddevice.query_devices()) if d['hostapi'] == api and 'CABLE' in d['name'] and d[f'max_{kind}_channels'])


def hear(seconds, channels):
    import sounddevice
    heard = sounddevice.rec(int(seconds * RATE), RATE, channels, 'float32', device=cable(sounddevice, 'input'), blocking=True)[RATE // 5:]
    tones = []
    for channel in heard.T:
        loud = numpy.sqrt((channel ** 2).mean()); power = abs(numpy.fft.rfft(channel * numpy.hanning(len(channel))))
        tones.append('silent' if loud < 1e-4 else f'{power[1:].argmax() * RATE / len(channel) + RATE / len(channel):.0f} Hz at {20 * numpy.log10(loud):.1f} dB')
    words = numpy.rint(heard * 32768).astype(int) & 0xFFFF; flat = words[:, :2].ravel()
    starts = int(((flat[:-1] == 0xF872) & (flat[1:] == 0x4E1F)).sum())
    print('   hears ' + ', '.join(tones) + (f'; {starts} packets of untouched surround' if starts else ''))


def share():
    """Whether another program can make sound at the same time."""
    import sounddevice
    try:
        with sounddevice.OutputStream(RATE, device=cable(sounddevice, 'output'), channels=sounddevice.query_devices(cable(sounddevice, 'output'))['max_output_channels']): print('   other programs can play too')
    except Exception as error: print(f"   other programs can't play: {error}")


match sys.argv[1:]:
    case ['speakers', channels]: speakers(int(channels))
    case ['hear', seconds, channels]: hear(float(seconds), int(channels))
    case ['share']: share()
