import run as api, time
import touch_console as touch
assert api.label=='baseline'
assert 'versionCode=5 ' in api.details()
touch.tap(542,349,'02-inn')
touch.quick()
touch.tap(722,33,'04-pause')
touch.send('1:102:1')
time.sleep(.25)
touch.send('1:102:0')
time.sleep(6)
api.run('shell','am','start','-n',api.activity)
time.sleep(5)
api.screen('06-return')
api.status()
