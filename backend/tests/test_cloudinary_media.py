import unittest
from unittest.mock import MagicMock,patch
from app import cloudinary_media as media

class CloudinaryMediaTests(unittest.TestCase):
    def test_upload_authenticated_and_reference(self):
        sdk=MagicMock()
        def upload(file,**kwargs):
            self.assertEqual(file.read(),b"jpeg")
            self.assertEqual(kwargs["type"],"authenticated")
            self.assertFalse(kwargs["overwrite"])
            return {"public_id":kwargs["public_id"],"type":"authenticated","format":"jpg"}
        sdk.uploader.upload.side_effect=upload
        with patch.object(media,"_sdk",return_value=sdk):
            ref=media.upload_photo("abc","before",b"jpeg")
            self.assertTrue(media.matches(ref,"abc","before"))
            self.assertFalse(media.matches(ref,"abc","after"))
            self.assertFalse(media.matches(ref,"other","before"))
            sdk.uploader.destroy.return_value={"result":"ok"}
            media.delete_photo(ref)
            self.assertEqual(sdk.uploader.destroy.call_args.kwargs["type"],"authenticated")

    def test_ref_validation_legacy_and_wrong_shape(self):
        for ref in ("https://example.com/image.jpg","civic/r/after-old.jpg","cloudinary:civic/foo/../../other","cloudinary:other/asset"):
            with self.assertRaises(media.MediaError):media.public_id(ref)

    def test_misconfigured_public_upload_is_rejected(self):
        sdk=MagicMock()
        sdk.uploader.upload.side_effect=lambda file,**kw:{"public_id":kw["public_id"],"type":"upload","format":"jpg"}
        with patch.object(media,"_sdk",return_value=sdk):
            with self.assertRaises(media.MediaError):media.upload_photo("abc","after",b"jpeg")

    def test_signed_url_stays_on_server(self):
        sdk=MagicMock()
        sdk.utils.private_download_url.return_value="https://api.cloudinary.com/private-test"
        ref="cloudinary:civic/abc/after-"+"a"*32
        response=MagicMock()
        response.headers={"Content-Type":"image/jpeg"}
        response.geturl.return_value="https://api.cloudinary.com/private-test"
        response.read.side_effect=[b"\xff\xd8",b"jpeg",b""]
        with patch.object(media,"_sdk",return_value=sdk),patch.object(media,"urlopen") as fetch:
            fetch.return_value.__enter__.return_value=response
            data=media.download_photo(ref)
            self.assertEqual(data,b"\xff\xd8jpeg")
            self.assertEqual(sdk.utils.private_download_url.call_args.kwargs["type"],"authenticated")
            self.assertEqual(fetch.call_args.args[0].full_url,"https://api.cloudinary.com/private-test")
            response.headers={"Content-Type":"text/html"}
            with self.assertRaises(media.MediaError):media.download_photo(ref)

if __name__=="__main__": unittest.main()
