import base64
import copy
import hashlib
import unittest
from remote_usb import validate_segments, session_name, Executor


class FlashGuards(unittest.TestCase):
    def setUp(self):
        self.actual = {'mac':'68:ee:8f:5f:46:28','chip':'esp32s3','flash_size_bytes':16777216}
        self.manifest = {'expected_mac':self.actual['mac'],'chip':'esp32s3',
            'flash_size_bytes':16777216,'flash_mode':'dio','flash_freq':'80m',
            'segments':[self.segment(0x20000,b'a'*4096)]}

    def segment(self, address, data):
        return {'address':address,'data':base64.b64encode(data).decode(),
                'sha256':hashlib.sha256(data).hexdigest()}

    def test_valid_artifact(self):
        result = validate_segments(self.manifest,self.actual,self.actual['mac'])
        self.assertEqual((result[0][0],len(result[0][1])),(0x20000,4096))

    def test_wrong_mac_chip_capacity(self):
        for key,value in [('expected_mac','68:ee:8f:60:6f:78'),('chip','esp32c3'),('flash_size_bytes',8388608)]:
            with self.subTest(key=key):
                bad=copy.deepcopy(self.manifest);bad[key]=value
                with self.assertRaises(ValueError):validate_segments(bad,self.actual,self.actual['mac'])

    def test_protected_board(self):
        actual={**self.actual,'mac':'d0:cf:13:31:63:d4'}
        manifest={**self.manifest,'expected_mac':actual['mac']}
        with self.assertRaisesRegex(ValueError,'Protected'):validate_segments(manifest,actual,actual['mac'])

    def test_sector_erase_overlap(self):
        self.manifest['segments']=[self.segment(0,b'a'*4097),self.segment(4096,b'b')]
        with self.assertRaisesRegex(ValueError,'overlap'):validate_segments(self.manifest,self.actual,self.actual['mac'])

    def test_hash_and_capacity_bounds(self):
        for change in ('hash','bounds','unaligned'):
            bad=copy.deepcopy(self.manifest)
            if change=='hash':bad['segments'][0]['sha256']='0'*64
            elif change=='bounds':bad['segments'][0]['address']=16777216
            else:bad['segments'][0]['address']=1
            with self.subTest(change=change):
                with self.assertRaises(ValueError):validate_segments(bad,self.actual,self.actual['mac'])

    def test_no_arbitrary_jobs(self):
        executor=object.__new__(Executor)
        with self.assertRaisesRegex(ValueError,'Unsupported'):executor.dispatch({'op':'erase_chip'})

    def test_readonly_guard_runs_before_hardware(self):
        executor=object.__new__(Executor);executor.allow_write=False
        with self.assertRaisesRegex(ValueError,'read-only'):executor.flash(self.manifest)

    def test_session_traversal_rejected(self):
        with self.assertRaises(ValueError):session_name('../another-user')


if __name__=='__main__':unittest.main()
