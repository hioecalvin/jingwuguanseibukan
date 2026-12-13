import type {ImgHTMLAttributes} from 'react';
export default function FixtureImage(props:ImgHTMLAttributes<HTMLImageElement>){
 // Real local artwork for visual checks; the fixture server serves only fixed logo paths.
 // eslint-disable-next-line @next/next/no-img-element
 return <img {...props} alt={props.alt??''}/>;
}
