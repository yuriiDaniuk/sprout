insert into storage.buckets
  (id, name, public, file_size_limit, allowed_mime_types)
values
  ('plant-photos', 'plant-photos', false, 10485760,
   ARRAY['image/png', 'image/jpeg'])
on conflict (id) do nothing;

-- Firebase tokens without a role claim use the anon database role.
-- Every request must still carry a verified token from this Firebase project.
create policy sprout_owner_photos on storage.objects
for all to anon, authenticated
using (
  bucket_id = 'plant-photos'
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/sprout-a6523'
  and auth.jwt()->>'aud' = 'sprout-a6523'
  and (storage.foldername(name))[1] = auth.jwt()->>'sub'
)
with check (
  bucket_id = 'plant-photos'
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/sprout-a6523'
  and auth.jwt()->>'aud' = 'sprout-a6523'
  and (storage.foldername(name))[1] = auth.jwt()->>'sub'
);
